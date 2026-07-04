# Review request

Review a change to the **`codex-review` skill's driver script** and two dependent doc updates.

## What changed and why

`codex-review` drives interactive Codex TUIs in WezTerm; its `codex_session.sh` runs a review/question
by sending Codex a prompt ("write your output to FILE, then reply DONE") and waiting for completion.
The old completion signal was **"the output file is non-empty"** — but Codex *streams* that file while
still generating, so a non-empty file could be a **partial/truncated** write. That race mattered
especially for a new caller (an orchestrator skill) that launches many reviews concurrently and parses
their `VERDICT:` lines programmatically.

The patch has **two parts**:

1. **`wait_written`** (completion signal) — used in both `cmd_review` and `cmd_ask`. It waits until the
   Codex turn has **finished generating** (no "Working ("/"esc to interrupt" for two consecutive reads)
   *and* the output file is non-empty, then returns. It deliberately does **not** grep the pane for
   `DONE`, because the prompt it sends literally contains "reply with exactly: DONE" and would
   false-match its own instruction echo.

2. **`ensure_trusted`** (folder-trust pre-seed) — called from `launch_session`. On first entry to a
   directory, Codex shows a modal "trust this folder?" dialog that `wait_ready` doesn't handle, so the
   pasted prompt falls into it and the turn hangs until timeout (this actually happened when a review
   was launched in a fresh `--workdir`). `ensure_trusted` writes the workspace root into Codex's
   `~/.codex/config.toml` as `[projects."<abs>"]` / `trust_level = "trusted"` (the same store the
   dialog writes) before launch, so no dialog appears. It is idempotent, respects an existing entry,
   and uses an `flock` so the orchestrator's concurrent fan-out of N reviews in one workdir cannot
   append a duplicate `[projects."x"]` table (which would be a TOML parse error).

## Scope to review (verify against source, don't trust this prose)

- `/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh` — the patch. Focus on:
  - `wait_written` and its two call sites (`cmd_review`, `cmd_ask`) — correctness of the idle-detection
    logic; any way it returns early on a partial file, or hangs / never returns, or regresses the
    keep-model-modal handling; interaction with the existing `wait_ready`/`wait_idle`; the
    reused-session (ask) vs fresh-session (review) cases; and whether removing the old file-poll loop
    lost anything (e.g. the timeout branch behaviour).
  - `ensure_trusted` and its call in `launch_session` — correctness and safety of editing the user's
    `~/.codex/config.toml`: the exact-string match, the flock-guarded concurrent-append (duplicate
    TOML table avoidance), path canonicalization vs what Codex actually keys trust on, respecting an
    existing entry, and any failure mode that could corrupt the config or silently fail to trust.
- `/home/pierre/Tools/orchestration/skill/SKILL.md` — the orchestrator's **Phase 4** was simplified to
  rely on the helper's return instead of a manual `--keep-open` + `.env` + pane-poll fallback. Check
  the new Phase 4 and the "Dependency (satisfied)" section are correct and consistent with the patched
  helper.
- `/home/pierre/.claude/skills/codex-review/SKILL.md` — prose updated to say the script now returns
  only on true completion. Check it no longer contradicts the patched behaviour.

Every finding (BLOCKER / WARN / NIT) with a concrete, actionable fix. End with a final line that is
exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
