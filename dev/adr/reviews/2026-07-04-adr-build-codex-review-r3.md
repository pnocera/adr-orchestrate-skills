# Re-review: adr build + orchestrate rubric coordination

## Findings

- WARN [../scripts/discover-adr-convention.sh:59](../scripts/discover-adr-convention.sh:59): the r3 `META_RE` fix is too broad. It was meant to tolerate template metadata suffixes like `Related ADRs:` and `Superseded by:`, but the `\b[^:=\n]{0,12}[:=]` tail applies to every metadata label, so real Context prose such as `Status quo: clients currently call /v1.` or `Date format: clients send ISO strings.` is classified as metadata and skipped. With no later prose line, `summary_excerpt()` falls back to the title only, weakening the overlap/ADR-as-DRY discovery path the helper is supposed to feed. Fix: make the suffixes explicit per label, e.g. match `status\s*[:=]`, `date\s*[:=]`, `related(?:\s+adrs?)?\s*[:=]`, and `supersed\w*(?:\s+by)?\s*[:=]` as separate alternatives, rather than allowing arbitrary suffix text on all labels; add a regression that keeps `Status quo:` and `Date format:` as prose while still skipping `Related ADRs:` and `Superseded by:`.

## Re-verified prior findings

- The `adr` design and analysis docs no longer carry the real Phase-0 rubric labels or pass-condition text outside `orchestrate/references/spec-quality.md`; the remaining `DESIGN.md` JSON example is a placeholder schema shape.
- The template metadata parser now handles the skill's own `Related ADRs:` and `Supersedes:` spellings when the delimiter is present: `- Related ADRs: 0001, 0002` parses to `["0001","0002"]`, `- Supersedes: 0003` parses to `0003`, and a delimiter-less related line does not match.
- Leading YAML front matter is stripped before summary extraction, and the repaired metadata matcher skips `Related ADRs:` in fallback scanning. A front-matter ADR with no `## Context` prose can now yield a later real prose sentence instead of `title:`/`status:` metadata.
- The CodeGraph ancestor bug remains closed: `discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr` reports `"has_codegraph": false` despite `/home/pierre/.codegraph`.
- The orchestrate rubric remains single-sourced from the JSON block: `rubric-drift.sh` regenerates the gate block and verifies both `spec-quality.md` and the embedded workflow `RUBRIC_GATE`, and `gatePrompt` interpolates that constant.

## Validation

- `bash -n /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh`
- `bash /home/pierre/Tools/orchestration/skills/adr/scripts/discover-adr-convention.sh /home/pierre/Tools/orchestration/skills/adr`
- `bash /home/pierre/Tools/orchestration/skills/orchestrate/tests/rubric-drift.sh`
- `node --check /home/pierre/Tools/orchestration/skills/orchestrate/scripts/orchestrate.workflow.js`
- Ad hoc regex/summary checks for `Related ADRs:`, `Supersedes:`, YAML front matter stripping, and the new `Status quo:` / `Date format:` false-positive cases.

VERDICT: FIXES_REQUIRED
