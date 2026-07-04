# Final re-review (round 5)

Re-review the skill in `/home/pierre/Tools/orchestration/skill/`. Your prior review returned
`VERDICT: FIXES_REQUIRED` (1 BLOCKER, 1 NIT), at
`/home/pierre/Tools/orchestration/reviews/2026-07-04-orchestrate-skill-final-codex-review-r4.md` —
read it and re-verify independently.

What I changed:
- **BLOCKER (`node_merges` was an unvalidated escape hatch).** `planProblems` now validates every
  `node_merges` entry before trusting it to redirect edge preservation: `into` must be a surviving
  node, and any `from` id (≠ into) must be ABSENT from `nodes` (a real merge removes the source);
  invalid mappings are flagged and do NOT redirect. Edge preservation now ledgers **only** by the
  original `consumer_id::token` (the target-ledger shortcut is gone), so a single target entry can't
  mask an unmerged consumer. The synthesis prompt now states a merge removes the `from` ids.
- **NIT (stale SKILL.md field lists).** The persist-plan list and the ratifiable-package list now
  include `node_merges`, `unresolved_dependencies`, and `escalations`.

I unit-tested the exact bogus-merge case from your review (consumer `b` left in `nodes`, edge dropped,
`node_merges:[{from:["b"],into:"a"}]`, only `a` ledgered) — it is now reported.

Do not trust that summary — re-verify against the files and say whether it is ready to ship. Files:
`skill/SKILL.md`, `skill/references/{rationale,goap-schema,critique-lenses,synthesis-contract}.md`,
`skill/scripts/orchestrate.workflow.js`. The workflow script is plain JS wrapped in an async context
by the engine (top-level `await`/`return` intentional; `node --check` mis-flags them, passes wrapped).

Every finding (BLOCKER / WARN / NIT) with a concrete fix. End with a final line that is exactly
`VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
