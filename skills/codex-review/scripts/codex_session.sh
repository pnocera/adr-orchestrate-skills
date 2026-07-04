#!/usr/bin/env bash
# codex_session.sh — drive *interactive* Codex sessions inside WezTerm.
#
# Two modes, both real `codex` TUIs running in standalone WezTerm GUI windows
# (launched with `wezterm start --always-new-process -- codex`) and driven via
# `wezterm cli send-text` / `get-text`:
#
#   ask     — send a question to a single, reusable ("unique") Q&A session. Codex
#             is told to write its COMPLETE answer to a file and reply "DONE"; we
#             wait for the turn to FINISH GENERATING and the file to be written
#             (see wait_written — no streamed-partial race, and long answers are
#             never truncated unlike a live pane scrape) and print it. The session
#             is auto-(re)started if it was never opened or the user closed it, and
#             runs with bypass so Codex can write the answer file unattended.
#
#   review  — open a FRESH session per review. Codex is told to read review
#             instructions from a file, write its full review to a file under a
#             reviews folder, and reply only "DONE". We wait for the turn to finish
#             generating AND the review file to be fully written (wait_written),
#             then close the window (unless --keep-open).
#
# If Codex pops its "Approaching rate limits — switch to a cheaper model?" modal,
# we dismiss it with Esc, which KEEPS the current model (never Enter, which would
# switch). The plain weekly-limit banner is just a notice and is left alone.
#
# No `set -e`: we drive a live TUI and must handle a failed wez call without
# aborting mid-sequence.
set -uo pipefail

WEZ_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/wezterm"
STATE_DIR="${CODEX_SESSION_STATE_DIR:-/tmp/codex-sessions}"
mkdir -p "$STATE_DIR"

die() { echo "codex_session: $*" >&2; exit 2; }

usage() {
  cat >&2 <<'EOF'
Usage:
  codex_session.sh start  [--session NAME] [--cwd DIR] [--bypass] [--force]
  codex_session.sh ask    [--session NAME] [--cwd DIR] (--text "Q" | --prompt-file F) [--timeout S]
  codex_session.sh review  --workdir DIR --instructions-file F
                           (--review-file F | --topic NAME [--reviews-dir D])
                           [--session NAME] [--timeout S] [--keep-open]
  codex_session.sh name   [--cwd DIR]
  codex_session.sh list
  codex_session.sh stop   --session NAME

Defaults: the Q&A session NAME defaults to a per-working-directory name
(qa-<dir>-<hash>), so each project gets its own reusable pane rooted correctly;
pass --session to override. review uses a fresh, unique session with
--dangerously-bypass-approvals-and-sandbox so Codex can write the review file.
EOF
}

# ---- low-level wez helpers ---------------------------------------------------
wez() { WEZTERM_UNIX_SOCKET="$1" wezterm cli "${@:2}"; }                 # wez SOCK <args...>
pane_text() { WEZTERM_UNIX_SOCKET="$1" wezterm cli get-text --pane-id "$2" 2>/dev/null; }
send_body() {  # paste TEXT (bracketed paste: inserts literally, never submits)
  printf '%s' "$3" | WEZTERM_UNIX_SOCKET="$1" wezterm cli send-text --pane-id "$2" >/dev/null 2>&1
}
send_enter() { printf '\r'   | WEZTERM_UNIX_SOCKET="$1" wezterm cli send-text --pane-id "$2" --no-paste >/dev/null 2>&1; }
send_esc()   { printf '\033' | WEZTERM_UNIX_SOCKET="$1" wezterm cli send-text --pane-id "$2" --no-paste >/dev/null 2>&1; }

sock_ok() { [ -S "$1" ] && WEZTERM_UNIX_SOCKET="$1" wezterm cli list >/dev/null 2>&1; }

# Dismiss the "switch model to save credits?" modal if present — Esc keeps the
# current model. Only acts when Codex is NOT mid-generation (so Esc can never
# interrupt a running answer). Returns 0 if it dismissed one.
maybe_keep_model() {
  local sock="$1" pane="$2" txt
  txt="$(pane_text "$sock" "$pane")"
  echo "$txt" | grep -qE 'Working \(|esc to interrupt' && return 1   # busy: leave it
  if echo "$txt" | grep -q 'Keep current model'; then
    send_esc "$sock" "$pane"; sleep 1
    echo "codex_session: kept current model (dismissed switch-model prompt)" >&2
    return 0
  fi
  return 1
}

# Wait until the TUI is up and idle (status line present, not generating).
# "TUI rendered" is detected version-robustly: older Codex builds showed a
# usage indicator ('% left'); v0.142.4+ (gpt-5.5) dropped it and the always-on
# signal is the bottom status line "<model> · <cwd>" (cwd starts with ~ or /),
# or the composer prompt glyph (›/❯). We accept any of these as "rendered" and
# then require the not-generating check, so we only return on a rendered, idle
# TUI. (Matching only '% left' made wait_ready time out against newer Codex even
# though the window was fully ready, abandoning the launched session.)
wait_ready() {
  local sock="$1" pane="$2" timeout="${3:-30}" i txt
  for ((i=0; i<timeout*2; i++)); do
    txt="$(pane_text "$sock" "$pane")"
    if echo "$txt" | grep -qE '% left|· ~|· /|›|❯'; then
      echo "$txt" | grep -qE 'Working \(|esc to interrupt' || return 0
    fi
    sleep 0.5
  done
  return 1
}

# Wait until a sent prompt finishes generating (no "Working"/"esc to interrupt"
# for two consecutive reads), handling the keep-model modal along the way.
wait_idle() {
  local sock="$1" pane="$2" timeout="${3:-180}" waited=0 idle=0 txt
  sleep 4                                   # let "Working" appear first
  while [ "$waited" -lt "$timeout" ]; do
    txt="$(pane_text "$sock" "$pane")"
    if echo "$txt" | grep -qE 'Working \(|esc to interrupt'; then
      idle=0
    elif echo "$txt" | grep -q 'Keep current model'; then
      send_esc "$sock" "$pane"; idle=0       # keep model, then keep waiting
    else
      idle=$((idle+1)); [ "$idle" -ge 2 ] && return 0
    fi
    sleep 3; waited=$((waited+3))
  done
  return 1
}

# Authoritative completion for a "write your output to FILE, then reply DONE" turn.
# Codex STREAMS the file while it is still generating, so a non-empty file ALONE can be a
# partial/truncated write — that is the race the old file-only heuristic had. Instead we wait until
# generation has STOPPED (no "Working ("/"esc to interrupt" for two consecutive reads) AND the file is
# non-empty; because Codex writes the file during the turn and replies DONE at the very end, once the
# turn is idle the streamed file is final. We deliberately do NOT grep the pane for "DONE": the prompt
# we send ("... reply with exactly: DONE") is echoed into the pane and would false-match. Handles the
# keep-model modal while waiting, and works for both fresh (review) and reused (ask) sessions because
# it tracks THIS turn's generation cycle, not scrollback. Returns 0 when FILE is complete, 1 on timeout.
wait_written() {
  local sock="$1" pane="$2" file="$3" timeout="${4:-900}" waited=0 idle=0 dead=0 txt tail
  sleep 4                                    # let "Working" appear before we test for idle
  while [ "$waited" -lt "$timeout" ]; do
    # A dead/closed pane reads as empty via pane_text (errors suppressed), which would otherwise look
    # like an idle TUI and could return success on a PARTIAL streamed file. So treat an unreachable
    # socket as a failure (tolerate one transient miss under concurrent load; fail on two in a row).
    if ! sock_ok "$sock"; then
      dead=$((dead+1)); [ "$dead" -ge 2 ] && return 2
      sleep 3; waited=$((waited+3)); continue
    fi
    dead=0
    txt="$(pane_text "$sock" "$pane")"
    tail="$(printf '%s\n' "$txt" | tail -n 10)"   # the busy indicator lives in the bottom status line;
    if printf '%s\n' "$tail" | grep -qE 'Working \(|esc to interrupt'; then   # scope to it so pasted
      idle=0                                                                   # prompt text can't false-match
    elif echo "$txt" | grep -q 'Keep current model'; then
      send_esc "$sock" "$pane"; idle=0        # keep current model, then keep waiting
    else
      idle=$((idle+1))
      [ "$idle" -ge 2 ] && [ -s "$file" ] && return 0   # turn finished generating + file fully written
    fi
    sleep 3; waited=$((waited+3))
  done
  return 1
}

# ---- session state -----------------------------------------------------------
state_file() { echo "$STATE_DIR/$1.env"; }

# Per-working-directory default name for the reusable Q&A session. Codex's
# workspace root is fixed at launch and scopes its file reads, so a `qa` pane
# created in project A must NOT be silently reused for questions asked from
# project B. Keying the default name by resolved cwd gives each project its own
# reusable pane, always rooted correctly. `--session NAME` still forces a name.
resolve_dir() { ( cd "$1" 2>/dev/null && pwd -P ) || printf '%s' "$1"; }
default_qa_name() {
  local d base h
  d="$(resolve_dir "$1")"
  base="$(basename "$d" | tr -c 'A-Za-z0-9' '-' | sed 's/--*/-/g; s/^-//; s/-$//')"
  h="$(printf '%s' "$d" | { md5sum 2>/dev/null || cksum; } | awk '{print $1}' | cut -c1-8)"
  printf 'qa-%s-%s' "${base:-root}" "$h"
}

session_alive() {  # NAME -> 0 if its window is still up
  local sf; sf="$(state_file "$1")"; [ -f "$sf" ] || return 1
  # shellcheck disable=SC1090
  ( . "$sf"; [ -n "${GUI_PID:-}" ] && kill -0 "$GUI_PID" 2>/dev/null && sock_ok "${SOCK:-}" )
}

# Pre-seed Codex folder-trust so a FIRST-time directory never blocks the launch on the interactive
# "trust this folder?" dialog. That dialog is modal and focused; wait_ready doesn't know about it, so
# the pasted prompt falls into it and the turn hangs until timeout. We add the workspace root to
# Codex's config.toml ([projects."<abs>"] / trust_level="trusted") — the same store the dialog writes.
# Codex may key trust on either the launch cwd OR the git top-level, so we seed BOTH (canonicalized).
# Idempotent, and safe under concurrent launches (the orchestrator fans out N reviews in one workdir):
# an flock guards against two launches appending a duplicate [projects."x"] table, which would be a
# TOML parse error. Matches only a real, whole-line table header (grep -qxF) so a commented-out stanza
# can't be mistaken for a live entry. Respects an already-present entry rather than overriding intent.
# On any failure it WARNS on stderr (never silent) so a subsequent trust-dialog hang is explainable.
ensure_trusted() {
  local cwd cfg root p roots=()
  cwd="$(resolve_dir "$1")"
  cfg="${CODEX_HOME:-$HOME/.codex}/config.toml"
  mkdir -p "$(dirname "$cfg")" 2>/dev/null || { echo "codex_session: cannot create $(dirname "$cfg"); trust dialog may block the launch" >&2; return 0; }
  [ -f "$cfg" ] || touch "$cfg" 2>/dev/null || { echo "codex_session: cannot write $cfg; trust dialog may block the launch" >&2; return 0; }
  roots=("$cwd")
  root="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)" && root="$(resolve_dir "$root")" && [ -n "$root" ] && [ "$root" != "$cwd" ] && roots+=("$root")
  (
    flock 9 || { echo "codex_session: could not lock $cfg; trust dialog may block the launch" >&2; exit 0; }
    for p in "${roots[@]}"; do
      case "$p" in *'"'*|*'\'*) echo "codex_session: path '$p' is unsafe as a TOML key; not seeding trust (dialog may appear)" >&2; continue;; esac
      grep -qxF "[projects.\"$p\"]" "$cfg" 2>/dev/null && continue   # anchored whole-line: a comment can't match
      printf '\n[projects."%s"]\ntrust_level = "trusted"\n' "$p" >> "$cfg"
    done
  ) 9>>"$cfg"
}

# Launch a fresh interactive codex window. Echoes "SOCK PANE" on success.
launch_session() {
  local name="$1" cwd="$2" bypass="$3" sf log gui_pid sock pane i
  sf="$(state_file "$name")"
  log="$STATE_DIR/$name.launch.log"
  [ -d "$cwd" ] || die "cwd does not exist: $cwd"
  ensure_trusted "$cwd"                            # avoid the first-run folder-trust dialog blocking the paste

  local args=(start --always-new-process --cwd "$cwd" -- codex)
  [ "$bypass" = "1" ] && args+=(--dangerously-bypass-approvals-and-sandbox)

  nohup wezterm "${args[@]}" >"$log" 2>&1 &
  gui_pid=$!
  disown 2>/dev/null || true

  # The standalone GUI names its control socket gui-sock-<gui_pid>; fall back to
  # scanning for the newest live socket whose pane cwd matches if that re-execs.
  sock="$WEZ_DIR/gui-sock-$gui_pid"
  for ((i=0; i<40; i++)); do
    sock_ok "$sock" && break
    sleep 0.5
  done
  if ! sock_ok "$sock"; then
    sock=""
    local cand
    for cand in $(ls -t "$WEZ_DIR"/gui-sock-* 2>/dev/null); do
      sock_ok "$cand" || continue
      if WEZTERM_UNIX_SOCKET="$cand" wezterm cli list 2>/dev/null | grep -qF "$cwd"; then
        sock="$cand"; break
      fi
    done
  fi
  [ -n "$sock" ] && sock_ok "$sock" || { echo "codex_session: could not reach new GUI; see $log" >&2; return 1; }

  pane="$(WEZTERM_UNIX_SOCKET="$sock" wezterm cli list 2>/dev/null | awk 'NR>1{print $3; exit}')"
  [ -n "$pane" ] || pane=0

  wait_ready "$sock" "$pane" 30 || { echo "codex_session: codex TUI did not become ready; see $log" >&2; return 1; }

  cat >"$sf" <<EOF
GUI_PID=$gui_pid
SOCK=$sock
PANE=$pane
CWD=$cwd
BYPASS=$bypass
EOF
  echo "$sock $pane"
}

ensure_session() {  # NAME CWD BYPASS -> ensures alive, echoes "SOCK PANE"
  local name="$1" cwd="$2" bypass="$3"
  if session_alive "$name"; then
    # shellcheck disable=SC1090
    ( . "$(state_file "$name")"; echo "$SOCK $PANE" )
  else
    launch_session "$name" "$cwd" "$bypass"
  fi
}

# ---- subcommands -------------------------------------------------------------
cmd_start() {
  local name="" cwd="$PWD" bypass=0 force=0
  while [ $# -gt 0 ]; do case "$1" in
    --session) name="$2"; shift 2;;
    --cwd) cwd="$2"; shift 2;;
    --bypass) bypass=1; shift;;
    --force) force=1; shift;;
    *) die "unknown arg to start: $1";;
  esac; done
  cwd="$(resolve_dir "$cwd")"
  [ -n "$name" ] || name="$(default_qa_name "$cwd")"
  if [ "$force" = "1" ] && session_alive "$name"; then cmd_stop --session "$name"; fi
  local sp; sp="$(ensure_session "$name" "$cwd" "$bypass")" || exit 1
  echo "session '$name' ready: sock/pane = $sp (cwd=$cwd)"
}

cmd_ask() {
  # 900s default: codex routinely takes several minutes to answer a question that requires reading
  # code/docs; a short wait gives up while codex is still working and the answer file lands later.
  local name="" cwd="$PWD" text="" pf="" timeout=900
  while [ $# -gt 0 ]; do case "$1" in
    --session) name="$2"; shift 2;;
    --cwd) cwd="$2"; shift 2;;
    --text) text="$2"; shift 2;;
    --prompt-file) pf="$2"; shift 2;;
    --timeout) timeout="$2"; shift 2;;
    *) die "unknown arg to ask: $1";;
  esac; done
  cwd="$(resolve_dir "$cwd")"
  [ -n "$name" ] || name="$(default_qa_name "$cwd")"
  [ -n "$text" ] || { [ -n "$pf" ] && [ -f "$pf" ] && text="$(cat "$pf")"; }
  [ -n "$text" ] || die "ask needs --text or --prompt-file"

  # Capture the answer from a FILE Codex writes (like review), not from a pane
  # scrape — a live `get-text` only sees the viewport and silently truncates long
  # answers. Writing the file unattended needs bypass, so the reusable Q&A session
  # runs with bypass. If an alive session has the wrong bypass mode, relaunch it
  # (its conversation history resets once on the switch).
  local need_bypass=1
  if session_alive "$name"; then
    local cur_bypass
    # shellcheck disable=SC1090
    cur_bypass="$( . "$(state_file "$name")" 2>/dev/null; echo "${BYPASS:-0}" )"
    [ "$cur_bypass" = "$need_bypass" ] || cmd_stop --session "$name" >/dev/null 2>&1
  fi

  local sp sock pane
  sp="$(ensure_session "$name" "$cwd" "$need_bypass")" || exit 1
  sock="${sp% *}"; pane="${sp#* }"

  # Persist each Q&A as a self-contained markdown file under a `qa/` folder in the WORKING
  # DIRECTORY (not a temp file), so the question + answer are a durable, browsable record.
  # Codex writes its answer there (it can, with bypass); we then fold the question in.
  local qa_dir="$cwd/qa"
  mkdir -p "$qa_dir" 2>/dev/null || qa_dir="$STATE_DIR"
  local ts slug answer_file
  ts="$(date +%Y%m%d-%H%M%S)"
  slug="$(printf '%s' "$text" | head -n1 | tr 'A-Z' 'a-z' | tr -c 'a-z0-9' '-' | sed 's/--*/-/g; s/^-//; s/-$//' | cut -c1-40)"
  [ -n "$slug" ] || slug="question"
  answer_file="$qa_dir/$ts-$slug.md"
  rm -f "$answer_file"   # clear any stale file so "non-empty" means THIS answer

  local msg="${text}

When you have finished, write your COMPLETE answer as Markdown to the file ${answer_file} (overwrite it if it exists). Do not print the answer in this chat. When the file has been written, reply with exactly: DONE"
  send_body "$sock" "$pane" "$msg"; sleep 0.5
  send_enter "$sock" "$pane"

  # Authoritative completion = the turn finished generating AND the answer file is fully written
  # (see wait_written — this closes the streamed-partial-file race the file-only heuristic had).
  local ok=0
  wait_written "$sock" "$pane" "$answer_file" "$timeout" && ok=1

  if [ "$ok" = "1" ]; then
    # Fold the question into the same file so it is a complete, self-contained Q&A record.
    local answer; answer="$(cat "$answer_file")"
    printf '# Q&A — %s\n\n## Question\n\n%s\n\n## Answer\n\n%s\n' "$ts" "$text" "$answer" > "$answer_file"
    echo "===== codex Q&A saved -> $answer_file ====="
    cat "$answer_file"
  else
    # Codex did not write the file in time: save the question + a pane-tail scrape (which may be
    # truncated) to the same qa/ record so nothing is lost, then exit non-zero.
    local pane_tail; pane_tail="$(pane_text "$sock" "$pane" | sed '/^[[:space:]]*$/d' | tail -n 60)"
    printf '# Q&A — %s (PANE FALLBACK — may be truncated)\n\n## Question\n\n%s\n\n## Answer (pane tail)\n\n%s\n' "$ts" "$text" "$pane_tail" > "$answer_file"
    echo "codex_session: no answer file after ${timeout}s; pane-tail fallback saved -> $answer_file" >&2
    cat "$answer_file"
    exit 1
  fi
}

cmd_review() {
  # 900s default: a review that reads the diff + source can run several minutes; don't give up early.
  local workdir="" instr="" review_file="" topic="" reviews_dir="" session="" timeout=900 keep_open=0
  while [ $# -gt 0 ]; do case "$1" in
    --workdir) workdir="$2"; shift 2;;
    --instructions-file) instr="$2"; shift 2;;
    --review-file) review_file="$2"; shift 2;;
    --topic) topic="$2"; shift 2;;
    --reviews-dir) reviews_dir="$2"; shift 2;;
    --session) session="$2"; shift 2;;
    --timeout) timeout="$2"; shift 2;;
    --keep-open) keep_open=1; shift;;
    *) die "unknown arg to review: $1";;
  esac; done
  [ -n "$workdir" ] && [ -d "$workdir" ] || die "review needs an existing --workdir"
  [ -n "$instr" ] && [ -f "$instr" ] || die "review needs an existing --instructions-file"
  if [ -z "$review_file" ]; then
    [ -n "$topic" ] || die "review needs --review-file or --topic"
    reviews_dir="${reviews_dir:-$workdir/reviews}"
    review_file="$reviews_dir/$(date +%F)-$topic-codex-review.md"
  fi
  mkdir -p "$(dirname "$review_file")" || die "cannot create review dir"
  [ -e "$review_file" ] && die "review file already exists; refusing to stomp: $review_file"
  [ -n "$session" ] || session="review-$(basename "${review_file%.*}")-$$"

  # absolutise paths so Codex (running in $workdir) resolves them unambiguously
  instr="$(cd "$(dirname "$instr")" && pwd)/$(basename "$instr")"
  review_file="$(cd "$(dirname "$review_file")" && pwd)/$(basename "$review_file")"

  local sp sock pane
  sp="$(launch_session "$session" "$workdir" 1)" || exit 1   # fresh, bypass on (must write file)
  sock="${sp% *}"; pane="${sp#* }"

  local msg="Please perform a review. First, read the review instructions in the file ${instr} and follow them exactly (they define what is being reviewed — it may be code, a design, an analysis, a document, or another artifact). Write your COMPLETE review as Markdown to the file ${review_file} (create the folder if it does not exist). Do not modify any other files, and do not print the review in this chat. When the review file has been written, reply with exactly: DONE"
  send_body "$sock" "$pane" "$msg"; sleep 0.5
  send_enter "$sock" "$pane"

  # Authoritative completion = the turn finished generating AND the review file is fully written
  # (see wait_written — this closes the streamed-partial-file race the file-only heuristic had).
  local ok=0
  wait_written "$sock" "$pane" "$review_file" "$timeout" && ok=1

  # A complete review ends in an exact final verdict line. Require it before declaring success, so a
  # truncated review (or a turn that ended without one) is treated as incomplete rather than trusted.
  local lastline=""
  [ "$ok" = "1" ] && lastline="$(grep -vE '^[[:space:]]*$' "$review_file" 2>/dev/null | tail -n1)"
  if [ "$ok" = "1" ] && printf '%s' "$lastline" | grep -qE '^VERDICT: (GO|FIXES_REQUIRED)[[:space:]]*$'; then
    echo "codex_session: review written -> $review_file ($lastline)"
    [ "$keep_open" = "1" ] || cmd_stop --session "$session" >/dev/null 2>&1
    exit 0
  else
    echo "codex_session: review did NOT complete cleanly within ${timeout}s (no final VERDICT line, or the pane died); leaving window open for inspection" >&2
    echo "  session: $session  sock: $sock  pane: $pane" >&2
    echo "  expected review file: $review_file" >&2
    echo "  --- pane tail ---" >&2
    pane_text "$sock" "$pane" | sed '/^[[:space:]]*$/d' | tail -n 30 >&2
    exit 1
  fi
}

cmd_name() {  # print the default per-cwd Q&A session name (for inspection/migration)
  local cwd="$PWD"
  while [ $# -gt 0 ]; do case "$1" in
    --cwd) cwd="$2"; shift 2;;
    *) die "unknown arg to name: $1";;
  esac; done
  default_qa_name "$(resolve_dir "$cwd")"
}

cmd_list() {
  local sf name
  shopt -s nullglob
  for sf in "$STATE_DIR"/*.env; do
    name="$(basename "${sf%.env}")"
    if session_alive "$name"; then echo "  $name  ALIVE"; else echo "  $name  dead"; fi
  done
}

cmd_stop() {
  local name=""
  while [ $# -gt 0 ]; do case "$1" in
    --session) name="$2"; shift 2;;
    *) die "unknown arg to stop: $1";;
  esac; done
  [ -n "$name" ] || die "stop needs --session NAME"
  local sf; sf="$(state_file "$name")"
  if [ -f "$sf" ]; then
    # shellcheck disable=SC1090
    ( . "$sf"; [ -n "${GUI_PID:-}" ] && kill "$GUI_PID" 2>/dev/null || true )
    rm -f "$sf"
    echo "stopped session '$name'"
  else
    echo "no such session: $name" >&2
  fi
}

# ---- dispatch ----------------------------------------------------------------
[ $# -ge 1 ] || { usage; exit 2; }
sub="$1"; shift
case "$sub" in
  start)  cmd_start "$@";;
  ask)    cmd_ask "$@";;
  review) cmd_review "$@";;
  name)   cmd_name "$@";;
  list)   cmd_list "$@";;
  stop)   cmd_stop "$@";;
  -h|--help) usage;;
  *) die "unknown subcommand: $sub";;
esac
