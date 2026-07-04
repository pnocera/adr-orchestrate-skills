# Re-review: adr build + orchestrate rubric coordination

## Findings

- WARN [../scripts/discover-adr-convention.sh:56](../scripts/discover-adr-convention.sh:56): the `Supersedes` / `Superseded by` parser behavior is now functionally correct, but the regression is still only protected by ad hoc verification. There is no checked-in `adr` helper test under `skills/adr`, even though the prior fix explicitly called for a regression covering both directions and this parser has already regressed through `Related ADRs`, `Status quo`, and `Superseded by` handling. A future metadata-regex edit can silently reverse the ledger relationship again while the existing `orchestrate/tests/rubric-drift.sh` still passes, because that guard covers only the Phase-0 rubric. Fix: add a checked-in `skills/adr/tests/discover-adr-convention.sh` (or equivalent) that builds temporary ADR ledgers and asserts `- Superseded by: 0004` yields `supersedes:null, superseded_by:"0004"`, `- Supersedes: 0003` yields `supersedes:"0003", superseded_by:null`, and preserves the existing `Related ADRs`, `Status quo`, `Date format`, and YAML-front-matter summary cases; document/run that test as part of the pre-ship validation for this skill.

## Re-verified Prior Findings

- The analysis/docs-only contract is now consistent: `ADR_ANALYSIS.md` says docs-only/no-op ADRs are authored as ADRs with no `orchestrate` handoff, not "expected to no-op"; the no-ledger branch is pinned to a user-confirmed single file by default; and ledger creation is no longer listed as an open question.
- The parser now separates the two supersession directions in the current code: `Supersedes:` populates `supersedes`, while `Superseded by:` populates `superseded_by` and leaves `supersedes` null.
- `DESIGN.md`'s `existing_adrs[]` schema now includes `superseded_by`, matching the script output.
- The previous metadata-skip false positives remain fixed in ad hoc fixtures: `Status quo:` and `Date format:` survive into summaries, while `Related ADRs:` and `Superseded by:` are skipped as metadata.
- The Phase-0 rubric remains single-sourced from `orchestrate/references/spec-quality.md`; the generated doc block and embedded workflow `RUBRIC_GATE` match, and `goap-schema.md` links to the canonical rubric rather than restating it.
- The CodeGraph ancestor behavior remains closed: a parent-only `.codegraph/` does not set `has_codegraph`, while a target-root `.codegraph/` does.

## Validation

- `bash -n /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh`
- `bash /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr`
- `bash /home/pierre/Tools/orchestration/skills/orchestrate/tests/rubric-drift.sh`
- `node --check /home/pierre/Tools/orchestration/skills/orchestrate/scripts/orchestrate.workflow.js`
- Ad hoc temp-ledger checks for `Supersedes:`, `Superseded by:`, `Related ADRs:`, `Status quo:`, `Date format:`, YAML front matter stripping, and CodeGraph root detection.

VERDICT: FIXES_REQUIRED
