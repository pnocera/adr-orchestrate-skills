# Re-review: adr build + orchestrate rubric coordination

## Findings

- WARN [../ADR_ANALYSIS.md:72](../ADR_ANALYSIS.md:72), [../ADR_ANALYSIS.md:125](../ADR_ANALYSIS.md:125), [../ADR_ANALYSIS.md:187](../ADR_ANALYSIS.md:187): `ADR_ANALYSIS.md` still contains pre-r4 contract text even though [../SKILL.md:20](../SKILL.md:20) points to it as full rationale for the shipped skill. It still says docs-only ADRs may be "expected to no-op", says the no-ledger case should "default to repo convention", and keeps ledger creation as an open question. That contradicts the built conductor/design contract: docs-only ADRs are authored with no `orchestrate` handoff, and no-ledger repos must get a user-confirmed single ADR path by default with index/ledger scaffolding only after explicit confirmation. Fix: update the analysis to match [../SKILL.md:67](../SKILL.md:67) and [../SKILL.md:118](../SKILL.md:118): remove the no-op promise, pin the no-ledger write behavior, and remove ledger creation from the open-questions list.

- WARN [../scripts/discover-adr-convention.sh:56](../scripts/discover-adr-convention.sh:56), [../scripts/discover-adr-convention.sh:128](../scripts/discover-adr-convention.sh:128), [../scripts/discover-adr-convention.sh:142](../scripts/discover-adr-convention.sh:142): the metadata skip fix also makes the field parser treat `Superseded by:` as active `supersedes`. In an ad hoc fixture containing `- Superseded by: 0004`, `existing_adrs[].supersedes` came back as `"0004"`, reversing the ledger relationship promised by the schema and template (`Supersedes`, not `Superseded by`). That can mislead the ADR-as-DRY overlap/supersession step before the conductor reads candidate bodies. Fix: split parsing from metadata skipping: parse only `supersedes\s*[:=]` into `supersedes`; either add a separate `superseded_by` field or keep `superseded\s+by\s*[:=]` only in `META_RE` for summary skipping. Add a checked-in regression for both directions.

## Re-verified prior findings

- The r3 `META_RE` false-positive itself is fixed. `Status quo:` and `Date format:` are retained as prose summary excerpts, while `Related ADRs:` and `Superseded by:` are skipped as metadata in summary scanning.
- The template metadata parser still handles `Related ADRs: 0001, 0002` as `["0001", "0002"]`.
- Leading YAML front matter is stripped before fallback summary scanning.
- The CodeGraph ancestor bug remains closed: `discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr` reports `"has_codegraph": false` even though `/home/pierre/.codegraph` exists.
- The Phase-0 rubric remains single-sourced from `orchestrate/references/spec-quality.md`; the generated doc block and embedded workflow `RUBRIC_GATE` match.

## Validation

- `bash -n /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh`
- `bash /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr`
- `bash /home/pierre/Tools/orchestration/skills/orchestrate/tests/rubric-drift.sh`
- `node --check /home/pierre/Tools/orchestration/skills/orchestrate/scripts/orchestrate.workflow.js`
- Ad hoc temp-ledger checks for `Status quo:`, `Date format:`, `Related ADRs:`, `Supersedes:`, `Superseded by:`, YAML front matter stripping, and the `Superseded by` parse-direction issue above.

VERDICT: FIXES_REQUIRED
