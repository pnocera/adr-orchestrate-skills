# Re-review request (round 6)

Re-review the `adr` skill build + coordinated `orchestrate` change. Your prior review returned
`VERDICT: FIXES_REQUIRED` with one WARN; it is at
`/home/pierre/Tools/orchestration/skills/adr/reviews/2026-07-04-adr-build-codex-review-r5.md` — read it
and re-verify independently.

The WARN (no checked-in regression test for the discovery parser, which had regressed three times) is
addressed: added `skills/adr/tests/discover-adr-convention.sh` — a checked-in test that builds temporary
ADR ledgers and asserts the full case set: both supersession directions (`- Superseded by: 0004` →
`supersedes:null, superseded_by:"0004"`; `- Supersedes: 0003` → `supersedes:"0003", superseded_by:null`),
`Related ADRs:` → numbers only, `Status quo:` / `Date format:` kept as prose excerpts, YAML front-matter
stripping, single-digit vs 4-digit numbering, and CodeGraph root scoping (root `.codegraph/` → true; a
non-git subdir does not climb to a parent). Verified it passes (18/18) AND fails when the r4
supersession bug is reintroduced. It is documented in `SKILL.md` as pre-ship validation.

Files: `/home/pierre/Tools/orchestration/skills/adr/**` (now including `tests/`) and the coordinated
`/home/pierre/Tools/orchestration/skills/orchestrate/{references/spec-quality.md,scripts/orchestrate.workflow.js,
references/goap-schema.md,SKILL.md,tests/rubric-drift.sh}`.

Every finding (BLOCKER / WARN / NIT) with a concrete fix. End with a final line that is exactly
`VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
