# Final re-review (round 3)

Re-review the skill in `/home/pierre/Tools/orchestration/skill/`. Your prior review returned
`VERDICT: FIXES_REQUIRED` (1 BLOCKER, 2 WARNs, 1 NIT), at
`/home/pierre/Tools/orchestration/reviews/2026-07-04-orchestrate-skill-final-codex-review-r2.md` —
read it and re-verify each finding independently. (You already accepted the B1 peer-dependency
contract; no change there.)

What I changed:
- **BLOCKER (dependency preservation validated vocabulary, not edges).** Reworked to **edge-level,
  exact** matching. `planProblems` now checks each *input* edge `(consumer id, canonical token)`
  survives on that node — or on its `node_merges` target — or is recorded in a new structured
  `unresolved_dependencies:[{consumer_id, token, reason}]` ledger. A producer-side `effects` entry no
  longer counts, and set-level "token appears somewhere" no longer counts. Added `node_merges` so a
  renamed/merged consumer can be followed.
- **WARN (substring ledger matching).** Removed all `JSON.stringify(...).includes(...)` matching. The
  no-producer, multiple-producer, dependency-drop, fact, assumption, and ESCALATE-conflict checks are
  now exact by canonical token / node id / `source::fact`. Escalations carry a `nodes` array matched
  by exact id to the conflict.
- **WARN (resume dropped `spec_path`).** State file now persists `spec` + `spec_path`; the resume
  invocation passes both back.
- **NIT (preflight didn't check the codex CLI).** Preflight now checks `codex` on PATH too.

Do not trust that summary — re-verify against the files and say whether it is ready to ship. Files:
`skill/SKILL.md`, `skill/references/{rationale,goap-schema,critique-lenses,synthesis-contract}.md`,
`skill/scripts/orchestrate.workflow.js`. The workflow script is plain JS wrapped in an async context
by the engine (top-level `await`/`return` intentional; `node --check` mis-flags them, passes wrapped).

Every finding (BLOCKER / WARN / NIT) with a concrete fix. End with a final line that is exactly
`VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
