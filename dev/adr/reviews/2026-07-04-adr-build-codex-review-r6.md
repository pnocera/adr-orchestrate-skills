# Re-review: adr build + orchestrate rubric coordination

## Findings

- NIT [../DESIGN.md:35](../DESIGN.md:35), [../DESIGN.md:239](../DESIGN.md:239): the design artifact's file layout and key-artifacts list still omit the new checked-in `tests/discover-adr-convention.sh` regression guard. `SKILL.md` now documents the pre-ship test correctly, so this is not a runtime or handoff blocker, but a maintainer following `DESIGN.md` alone could miss the parser guard that closed the r5 warning. Fix: add `tests/discover-adr-convention.sh` to the `skills/adr/` layout and key-artifacts/pre-ship validation text in `DESIGN.md`.

## Re-verified Prior Findings

- The r5 WARN is functionally addressed: `skills/adr/tests/discover-adr-convention.sh` exists, is executable, and passes all 18 assertions covering no-ledger defaults, both supersession directions, `Related ADRs:`, `Status quo:` / `Date format:` prose excerpts, YAML front-matter stripping, single-digit and 4-digit numbering, and CodeGraph root scoping.
- The discovery parser now separates the two ledger directions: `Supersedes:` populates `supersedes`, while `Superseded by:` populates `superseded_by` and leaves `supersedes` null.
- The `existing_adrs[]` schema and docs still include `superseded_by`, and the no-ledger / docs-only contracts remain consistent across `ADR_ANALYSIS.md`, `DESIGN.md`, and `SKILL.md`.
- The Phase-0 rubric remains single-sourced from `orchestrate/references/spec-quality.md`: the generated doc block and embedded workflow `RUBRIC_GATE` match the JSON, `gatePrompt` interpolates `RUBRIC_GATE`, and `goap-schema.md` links to the canonical rubric rather than restating it.
- The coordinated `orchestrate` workflow still parses syntactically, keeps the no-op route behind the derive step, and preserves the gate-before-noop ordering that `adr` now accounts for by not handing docs-only ADRs to `orchestrate`.

## Validation

- `bash -n /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh`
- `bash /home/pierre/Tools/orchestration/skills/adr/tests/discover-adr-convention.sh`
- `bash /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr`
- `bash /home/pierre/Tools/orchestration/skills/orchestrate/tests/rubric-drift.sh`
- `node --check /home/pierre/Tools/orchestration/skills/orchestrate/scripts/orchestrate.workflow.js`

VERDICT: GO
