# Re-review request (round 2)

Re-review the `adr` skill build + the coordinated `orchestrate` change. Your prior review returned
`VERDICT: FIXES_REQUIRED` (2 BLOCKERs, 3 WARNs); it is at
`/home/pierre/Tools/orchestration/skills/adr/reviews/2026-07-04-adr-build-codex-review.md` — read it and
re-verify each independently against the current files.

What changed:
- BLOCKER (has_codegraph climbed arbitrary ancestors): `discover-adr-convention.sh` now checks only the
  target root and, if inside a git repo, its top-level — never `~/.codegraph`. Verified it now returns
  `has_codegraph: false` for the adr skill dir.
- BLOCKER (drift test ignored non-bullet content): `rubric-drift.sh` now extracts each sentinel region
  in full, drops only blank lines, and compares the whole normalized content to the regenerated block —
  so an extra non-bullet rule inside `RUBRIC_GATE` fails the test (verified). It also asserts exactly one
  begin/end sentinel pair per file and that `gatePrompt` interpolates `${RUBRIC_GATE}`.
- WARN (adr rubric derivatives): removed the copied pass-condition wording and the "satisfies the …
  dimension" parentheticals from `adr-template.md`; softened `verification-modes.md`'s source note; and
  `SKILL.md` now states the section↔dimension mapping and pass conditions load from `spec-quality.md` at
  runtime. Verified no rubric pass-condition text remains in the adr skill.
- WARN (summary_excerpt grabbed metadata): now prefers the first prose sentence under `## Context`,
  skipping headings/front-matter/metadata; verified.
- WARN (single-digit ledgers ignored): `NUM_RE` now allows `\d+`; width is derived from observed
  filenames (a `1-*.md` ledger yields `next_number: "2"`, format `%01d`); verified.

Files: `/home/pierre/Tools/orchestration/skills/adr/**` and the coordinated
`/home/pierre/Tools/orchestration/skills/orchestrate/{references/spec-quality.md,scripts/orchestrate.workflow.js,
references/goap-schema.md,SKILL.md,tests/rubric-drift.sh}`. The workflow is plain JS wrapped in an async
context by the engine (top-level await/return intentional; node --check passes wrapped).

Every finding (BLOCKER / WARN / NIT) with a concrete fix. End with a final line that is exactly
`VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
