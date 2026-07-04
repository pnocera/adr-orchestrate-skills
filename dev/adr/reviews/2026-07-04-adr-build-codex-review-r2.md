# Re-review: adr build + orchestrate rubric coordination

## Findings

- WARN [../DESIGN.md:72](../DESIGN.md:72), [../DESIGN.md:85](../DESIGN.md:85), [../ADR_ANALYSIS.md:57](../ADR_ANALYSIS.md:57): the `adr` skill still carries local Phase-0 rubric derivatives outside the runtime/reference docs. `DESIGN.md` enumerates the five dimension labels and includes a concrete JSON example with the real `Acceptance criteria present` label and pass-condition text; `ADR_ANALYSIS.md` also restates the dimension list. That contradicts the build contract that no rubric copy remains anywhere in `adr/**`, and these files are not just archived review material: `SKILL.md` points to them as full rationale. If `spec-quality.md` changes, this stale local wording can drift and mislead the next maintainer even though the runtime conductor reads the canonical JSON. Fix: remove the real dimension labels/pass-condition examples from `DESIGN.md` and `ADR_ANALYSIS.md`, or replace them with placeholder schema-shape examples that do not encode the current rubric; keep references to `orchestrate/references/spec-quality.md` as the only place to inspect actual dimensions.

- WARN [../scripts/discover-adr-convention.sh:55](../scripts/discover-adr-convention.sh:55), [../references/adr-template.md:16](../references/adr-template.md:16): the ledger parser misreads the metadata label emitted by the skill's own template. For `- Related ADRs: 0001, 0002`, the current `RELATED` regex captures `ADRs: 0001, 0002`, so `existing_adrs[].related` becomes `["ADRs:", "0001", "0002"]`. That pollutes the JSON schema the conductor relies on for the ADR-as-DRY overlap/linking step. Fix: accept the optional `ADRs?` suffix as part of the label, require the delimiter after the full label, and parse only the value, e.g. `related(?:\s+adrs?)?\s*[:=]\s*(.+?)`; add a regression case matching the template's `Related ADRs` spelling.

- WARN [../scripts/discover-adr-convention.sh:56](../scripts/discover-adr-convention.sh:56), [../scripts/discover-adr-convention.sh:66](../scripts/discover-adr-convention.sh:66): the `summary_excerpt` metadata fix is still partial. It only rejects individual `---` delimiter lines, not the YAML front-matter block they enclose, and `META_RE` misses labels such as `Related ADRs:`. In a front-matter-based ADR with no usable `## Context` prose, fallback summary can still become `title: ...` / `adr: ...` metadata, which is the same failure mode the round-1 warning targeted. Fix: strip a leading YAML front-matter block before scanning, expand `META_RE` for the repo-template metadata labels, and add regression cases for front matter plus an empty/missing Context section.

## Re-verified prior findings

- The CodeGraph ancestor bug is closed for the reviewed checkout: `discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr` reports `"has_codegraph": false` and no longer climbs to `/home/pierre/.codegraph`.
- The drift guard now compares the full non-blank sentinel content against the regenerated JSON-derived block, asserts exactly one begin/end pair per derived copy, and the checked-in `RUBRIC_GATE` is interpolated into `gatePrompt`.
- The runtime/reference `adr` files no longer embed the copied rubric pass-condition wording in `SKILL.md`, `adr-template.md`, `verification-modes.md`, or `reformulation-patterns.md`; the remaining drift issue is the root design/analysis docs called out above.
- Single-digit numeric ledgers are handled by inspection: `NUM_RE` permits `\d+`, width is derived from observed filename numbers, and a width-1 ledger will use `%01d`.

## Validation

- `bash -n /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh`
- `bash /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr`
- `bash /home/pierre/Tools/orchestration/skills/orchestrate/tests/rubric-drift.sh`
- `node --check /home/pierre/Tools/orchestration/skills/orchestrate/scripts/orchestrate.workflow.js`

VERDICT: FIXES_REQUIRED
