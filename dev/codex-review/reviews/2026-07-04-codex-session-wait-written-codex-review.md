# Review

## Findings

### BLOCKER: `wait_written` can still return success for a partial file if the pane dies

`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:129-144` treats any `pane_text` output with no `Working (` / `esc to interrupt` as an idle TUI. `pane_text` suppresses errors (`:57`), so a crashed/closed WezTerm pane is indistinguishable from a genuinely idle Codex turn. If Codex has streamed a non-empty partial review file and then the process/window dies, two empty reads plus `[ -s "$file" ]` return success. `cmd_review` then exits 0 and may close the session (`:382-388`), even though the review was not complete.

Concrete fix: make `wait_written` distinguish "live idle TUI" from "cannot read pane". For example, have `pane_text` return status, call `sock_ok`/`wezterm cli list` during the wait, and fail if the pane/socket is gone before completion. For `review`, also validate that the final physical line is exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED` before returning success; otherwise leave the window open and exit non-zero.

### WARN: `ensure_trusted` seeds the passed cwd, not necessarily Codex's trust key

`ensure_trusted` writes `[projects."<resolved cwd>"]` (`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:177-185`), but `cmd_review` passes the original `--workdir` through to `launch_session` without canonicalizing it (`:356-372`), and Codex's trust prompt applies trust to the project/repository root rather than necessarily the literal launch cwd. A review launched from a repo subdirectory or through a symlink can therefore pre-seed one path while Codex asks trust for another path, leaving the first-run modal race in place.

Concrete fix: compute the same trust root Codex will use before launch. At minimum, canonicalize `workdir` in `cmd_review` before passing it to `launch_session`, and pre-seed the canonical git top-level when `git -C "$cwd" rev-parse --show-toplevel` succeeds. If Codex may still key non-git folders by cwd, seed both the canonical cwd and canonical git root under the same `flock`.

### WARN: the config edit is not TOML-safe and can silently skip required trust

The exact-string check in `ensure_trusted` (`:184-188`) matches the key anywhere in the file. A commented-out stanza like `# [projects."/path"]` makes the function return without adding trust, so the modal can still appear. The formatter also skips paths containing `"` but does not escape backslashes, newlines, or other TOML basic-string escapes before `printf '\n[projects."%s"]...'`, so a valid POSIX path can produce invalid TOML or the wrong key. Most write failures are swallowed with `return 0`, so the caller proceeds as if trust was handled.

Concrete fix: use a TOML-aware updater if available, or at least add a small TOML key escaper and match only real table headers with an anchored, non-comment regex. If the config cannot be created/locked/written, emit a warning and let `launch_session` handle the trust dialog explicitly instead of silently continuing into the known hang.

### WARN: Phase 4's sample paths are relative to the caller, not `--workdir`

`/home/pierre/Tools/orchestration/skill/SKILL.md:165-173` tells the conductor to pass `reviews/<run>-...` paths while also passing `--workdir "$WORKDIR"`. The helper does not resolve those paths relative to `--workdir`: it checks the instructions file before absolutizing it and uses the current shell directory for both paths (`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:357-369`). If the conductor is not already `cd`'d into `$WORKDIR`, the instructions lookup fails, or the review file is created under the wrong `reviews/` directory.

Concrete fix: change the Phase 4 command to use absolute paths, e.g. `--instructions-file "$WORKDIR/reviews/<run>-<lens>-r<round>-codex-instructions.md"` and `--review-file "$WORKDIR/reviews/<run>-<lens>-r<round>-codex-review.md"`, or explicitly `cd "$WORKDIR"` before launching and say that this is required.

### WARN: Phase 4 does not specify the helper's non-zero timeout path

The new Phase 4 says a running-but-slow review "will simply return later" (`/home/pierre/Tools/orchestration/skill/SKILL.md:175-180`), but `cmd_review` has a finite timeout. On timeout, `wait_written` returns non-zero, the helper exits 1, leaves the window open, and may leave a partial review file behind (`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:382-395`). At that point there is no future process completion notification to wait for, and retrying the same review file is blocked by the existing-file guard (`:363-365`).

Concrete fix: document the non-zero branch in Phase 4. Capture each background command's exit status; on non-zero, distinguish startup failure with no alive session/no review file from timeout with an alive session or partial file. For timeout, either wait via a deliberate recovery path until the final verdict line appears, or stop/rename/remove the partial artifact before relaunching with a larger `--timeout`.

### WARN: `codex-review` docs still say non-empty review file means done

`/home/pierre/.claude/skills/codex-review/SKILL.md:185-190` correctly says not to poll for a non-empty review file, but the recovery snippet immediately below says `ls -l <review-file> # exists & non-empty => done` (`:192-194`). That directly contradicts the patched completion contract and can reintroduce the streamed-partial-file race for anyone following the monitoring section.

Concrete fix: replace that snippet comment with something like `after the helper returns, inspect the final file` or `exists/non-empty is only evidence that Codex has started writing; it is not a completion signal`.

### NIT: `wait_written` greps the whole pane for status text

`wait_written` searches the entire pane text for `Working (` and `esc to interrupt` (`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:133-140`). In `ask`, arbitrary user text is pasted into the pane (`:314-318`), so a question about those exact strings can keep matching its own echoed prompt and wait until timeout even after Codex is done.

Concrete fix: restrict busy detection to the current status/composer area instead of the whole viewport, or use a more precise bottom-status-line parser. The same helper can then be reused by `wait_ready`, `wait_idle`, and `wait_written`.

## Notes

`bash -n` passes for the driver script. `shellcheck` only reported existing informational issues plus the fragile `ls` iteration; none changed the findings above.

VERDICT: FIXES_REQUIRED
