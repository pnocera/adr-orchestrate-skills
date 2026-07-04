# Review

## Findings

### BLOCKER: `spec-quality.md` is still two rubric sources unless the table and gate block are tied together

`DESIGN.md:71-79`, `DESIGN.md:90-100`, and `DESIGN.md:131-153` split the canonical rubric into two independently edited representations: the dimension table that `adr` reads for elicitation/self-check, and the sentinel-delimited gate block that `orchestrate.workflow.js` embeds and the drift guard compares. The new drift guard verifies the gate block against the workflow, but it does not verify that the table's `pass_condition`s and the gate block's scoring prose are the same contract. That leaves the same split-brain failure inside `spec-quality.md`: the table can change and make `adr` ask/check new criteria while the workflow still gates on the old block, or the gate block can change while `adr` continues using stale table rows. The current workflow prompt is a prose rubric (`orchestrate.workflow.js:353-359`), so this is the exact boundary that must be guarded.

This violates the analysis requirement that "well-specified" is one definition with two consumers (`ADR_ANALYSIS.md:107-119`). The example table row also shows why this matters: it includes the stricter `>=1 automated-test-shaped if code-change` rule (`DESIGN.md:74-76`), while the existing gate prompt only says "acceptance criteria present" (`orchestrate.workflow.js:356-357`). Without a generated or checked relationship between the table and gate block, `adr` can be stricter or looser than Phase 0 while still claiming to score "exactly as `orchestrate`'s Phase 0 will" (`DESIGN.md:151-153`).

Fix: make the dimension table the only authored source and generate the sentinel gate block from it, then have `rubric-drift.sh` fail if either the checked-in block or the workflow region differs from generated output. If the gate block must remain authored prose, add a second required drift check that parses the table and proves every dimension id/pass condition is represented in the gate block, and stop claiming "nothing on the `adr` side to drift" until that guard exists. Prefer a strict machine-readable schema for the table, such as YAML/JSON front matter or a fenced JSON block, so generation is deterministic.

### WARN: CodeGraph detection is collected but not wired into the grounding flow

`DESIGN.md:108-116` includes `has_codegraph` in discovery output, and `DESIGN.md:142-144` requires thin affected-code anchors, but the conductor flow never says to use CodeGraph when that flag is true. The analysis explicitly made this part of the thin-grounding contract: detect `.codegraph/`, use it when present, otherwise fall back to grep/glob (`ADR_ANALYSIS.md:130-135`). As written, an implementation can satisfy the design by detecting CodeGraph and then ignoring it during anchor discovery, losing the higher-fidelity symbol/call-path grounding the analysis required.

Fix: add an operational sentence to Phase 2: when `discovery.has_codegraph` is true, use `codegraph explore` / the CodeGraph MCP before grep/glob to identify the capped anchor set; only fall back to `rg`/glob/read when no `.codegraph/` exists or CodeGraph fails.

### NIT: §3.2 still miscounts the coordinated edit list

`DESIGN.md:81-88` is titled "The two edits that de-duplicate `orchestrate`" but lists three `orchestrate` edits, and the full coordinated change is four files once the new `spec-quality.md` is included. The content now includes the previously missing `orchestrate/SKILL.md` edit, so this is just confusing wording.

Fix: rename the heading to "The orchestrate edits" or "The coordinated file changes" and list all four files explicitly.

## Prior Findings Rechecked

The prior handoff/provenance, docs-only/no-op, `existing_adrs[]` schema, test-shaped acceptance criterion escalation, and `orchestrate/SKILL.md` reference-list issues are addressed in the revised design (`DESIGN.md:108-122`, `DESIGN.md:131-141`, `DESIGN.md:156-166`, `DESIGN.md:191-204`). The previous name-only drift guard is improved for the workflow-embedded gate block (`DESIGN.md:90-97`), but remains incomplete because the `adr`-consumed table is not guarded against that block.

VERDICT: FIXES_REQUIRED
