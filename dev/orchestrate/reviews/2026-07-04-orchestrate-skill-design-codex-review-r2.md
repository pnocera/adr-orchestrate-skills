# Re-review: orchestrate skill design r2

Reviewed artifact: `DESIGN.md` revision r2.
Grounding read: `orchestration.jpeg`, `ANALYSIS.md`, prior review `reviews/2026-07-04-orchestrate-skill-design-codex-review.md`, `/home/pierre/.claude/skills/codex-review/SKILL.md`, and the current `codex_session.sh review` completion behavior.

## BLOCKER

None. The four r1 blockers are substantively addressed: the fan-out count now permits `0..8`, the loop has an executable all-`GO` / human-acceptance exit, the `codex_session.sh` non-empty-file race is called out as a hard prerequisite instead of assumed solved, and node dependencies are split from already-true facts.

## WARN

1. `DESIGN.md:138-144` still under-specifies dirty-worktree provenance. It records `{commit + diff_hash}` and says evidence is validated "against that snapshot", but a hash alone is not a snapshot: after concurrent edits, the conductor can detect that the dirty diff changed only if it recomputes and compares the hash, and it cannot reconstruct the originally cited dirty file contents or line ranges. That leaves the r1 drift concern only partially fixed.

   Recommended fix: persist either the full dirty patch (`git diff --binary`) or a source snapshot for cited files, plus a per-citation content hash/snippet hash. Require the provenance lens to compare the current worktree to the captured hash before auditing; on mismatch, abort the round or ask the human to re-snapshot.

2. `DESIGN.md:207-209` makes a structured findings block mandatory for every lens, but `DESIGN.md:250-256` says structured normalization is opt-in only for unattended low-risk shipping. Those two contracts conflict, and they matter because mandatory structure trades off against the codex-review skill's minimal-instructions discipline.

   Recommended fix: choose one contract. If structured findings are always required, remove the "optional automation" wording and make the parser part of the primary loop. If all-`GO` / human acceptance is the primary mode, change Phase 4 to require only the final `VERDICT:` line and require structured findings only when the optional low-risk exit is enabled.

3. `DESIGN.md:152-164` defines the `0`-workstream route as "stop and report why", but the script sketch treats the workstream output as an array and then reads `workstreams.reason` (`DESIGN.md:348-350`). An empty array cannot carry the reason, so the no-op route is not actually machine-readable as sketched.

   Recommended fix: make `WORKSTREAMS_SCHEMA` an object such as `{ route: "noop" | "lanes", reason, workstreams, dropped_or_merged_lanes }`, and update the sketch to branch on `route` rather than overloading an array.

4. The keep-open fallback for the `codex_session.sh` completion race is not fully specified. `DESIGN.md:215-218` says the conductor can run reviews with `--keep-open` and poll `wezterm cli get-text`, but the current helper's success path prints only the review path/verdict and exits once the file is non-empty (`codex_session.sh:330-342`). To poll the pane reliably, the conductor also needs a deterministic session name and a way to recover the socket/pane IDs.

   Recommended fix: either make the upstream helper patch mandatory, or specify the fallback precisely: launch each lens with `--session orchestrate-<run>-<lens>-r<round> --keep-open`, then read the session state or have the helper print `{session, sock, pane}` before returning; do not treat the helper process exit as review completion.

5. `DESIGN.md:121-123` requires evidence only for `existing-code` facts. That is enough for source-code citations, but it makes `spec`, `human`, and `external` facts hard to audit even though they can materially affect the plan, especially when human acceptance is recorded later (`DESIGN.md:247-248`).

   Recommended fix: require a lightweight provenance reference for every existing fact: spec path/section or line, human-answer record id and timestamp, or external URL/document/version and retrieval date. Keep the heavier source-line audit only for `existing-code`.

## NIT

1. `DESIGN.md:97`, `DESIGN.md:124-127`, and `DESIGN.md:185` use `requires_nodes` for values that are actually normalized effect/fact tokens, not node IDs. That name will invite schema and implementation mistakes.

   Recommended fix: rename the field to `requires_effects` or `requires_facts`, or explicitly state that `requires_nodes` contains effect tokens and is resolved to producing nodes during synthesis.

2. The loop counter in `DESIGN.md:237-245` is off by one if `MAX_ROUNDS` means "maximum panel attempts": with `round = 0` and the cap check after running the panel, `MAX_ROUNDS = 3` permits four panel runs (`0`, `1`, `2`, `3`) before escalation.

   Recommended fix: define whether `MAX_ROUNDS` counts retries or total panel attempts. If it counts attempts, increment before the cap check or compare `round + 1 >= MAX_ROUNDS`.

3. `DESIGN.md:116` says `risk` feeds "panel tiering & exit", but the primary exit in §5 no longer uses risk except in the optional structured low-risk mode.

   Recommended fix: change the comment to "feeds provenance tiering and optional low-risk exit" so the schema example matches the loop contract.

## R1 verification summary

- B1 fixed: the minimum-of-2 clamp is gone, and `0`, `1`, `2..8`, and `>8` routes are described.
- B2 fixed in principle: the primary exit no longer depends on unstructured risk parsing; the remaining issue is the mandatory-vs-optional structured block contradiction noted above.
- B3 fixed in principle: the helper race is acknowledged as a prerequisite; the remaining issue is specifying the keep-open fallback handles.
- B4 fixed: node dependencies are separated from existing facts and open assumptions.
- WARN2, WARN3, WARN4, WARN5, WARN6, NIT1, NIT2, and NIT3 are addressed.
- WARN1 is only partially addressed because `diff_hash` identifies dirty state but does not preserve auditable dirty content.

VERDICT: GO
