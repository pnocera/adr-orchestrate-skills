# Review

## Findings

### BLOCKER: `adr` still has an unguarded local derivative of the spec-quality rubric

`DESIGN.md:31-33`, `DESIGN.md:95-99`, and `DESIGN.md:160-161` make `references/elicitation-guide.md` a per-rubric-dimension artifact, while `DESIGN.md:166-171` says `adr` must never embed a rubric copy. The GO'd analysis is stricter: `adr` reads `orchestrate/references/spec-quality.md` for elicitation and exit self-check and ships no rubric copy of its own (`ADR_ANALYSIS.md:107-119`). As designed, the five dimensions are repeated in the `adr` conductor/materials but only the workflow prompt is drift-guarded. If `spec-quality.md` adds or changes a dimension, `adr` can keep asking stale questions while still claiming to validate against the same rubric.

Fix: make `spec-quality.md` the dimension-keyed source for both scoring and elicitation. Either move the dimension IDs, labels, pass conditions, and elicitation hints into that file, or add an `adr` drift test that parses `spec-quality.md` and verifies every dimension-keyed `adr` reference has exactly matching keys and no extras. Keep `elicitation-guide.md` limited to generic "weak answer -> verifiable reformulation" patterns unless it is covered by that test.

### BLOCKER: the proposed drift guard checks names, not rubric semantics

`DESIGN.md:58-66` says `spec-quality.md` will contain each dimension plus a one-line elaboration, but the drift test only "extracts each rubric dimension" and asserts each appears in `orchestrate.workflow.js`. That is weaker than the analysis's promised verbatim rubric-substring guard (`ADR_ANALYSIS.md:112-116`). It would pass if the gate prompt still contains "constraints stated" but the canonical elaboration changes in a way that changes pass/fail behavior. That recreates the exact split-brain failure the coordinated change is meant to prevent.

Fix: define a canonical rubric block with stable sentinels or a structured schema in `spec-quality.md`, then make `rubric-drift.sh` compare the normalized full block, including elaborations, against the embedded `gatePrompt` text in `orchestrate.workflow.js`. Better yet, generate the embedded gate rubric from the canonical block at build/update time and have the drift test fail when the generated output differs.

### WARN: the handoff shape can bypass `orchestrate`'s provenance preflight

`DESIGN.md:121-124` presents the code-change handoff as `{ spec: <text>, spec_path: <path> }`. That matches the spec text/path requirement, but it is not the complete workflow invocation contract. `orchestrate/SKILL.md:50-93` requires the conductor to bind run provenance, snapshot dirty state, and pass `provenance` with `spec` and `spec_path`; the workflow then uses that data for source-fact provenance (`orchestrate.workflow.js:17-22`, `orchestrate.workflow.js:344-347`). If `adr` implements this as a direct workflow call with only the two fields shown, the resulting plan loses the audit anchor that `orchestrate` requires.

Fix: state that `adr` hands off to the `orchestrate` skill/conductor with the ADR path/text, not directly to the workflow. If the build intends to call the workflow directly, the design must import the full `orchestrate` Phase 0 preflight and pass `provenance` as well.

### WARN: the docs-only/no-op promise is not quite true with the current gate order

`DESIGN.md:125-126` says a docs-only/no-op ADR should not be run through `orchestrate` "or would no-op." In the current workflow, the spec-quality gate runs before the derive step that can return `route:"noop"` (`orchestrate.workflow.js:353-362` before `orchestrate.workflow.js:372-373`). A non-code ADR that correctly avoids implementation-style criteria may fail the code-planning rubric before the workflow ever reaches the no-op route.

Fix: remove the "would no-op" promise from the `adr` design unless `orchestrate` is also changed to classify no-op before the code-planning quality gate. The safe contract is: docs-only/no-op ADRs are authored as ADRs, `adr` does not offer an `orchestrate` handoff, and users who force the handoff may see the current gate block before no-op classification.

### WARN: ADR overlap detection needs a stronger artifact contract than `existing_adrs[]`

`DESIGN.md:77-91` makes ledger discovery load-bearing for ADR-as-DRY, but the helper contract only says it prints `existing_adrs[]`. If that array is just paths/titles, the conductor cannot reliably detect overlapping decisions; if it is full ADR text, the helper can become noisy and expensive on mature ledgers. This is where duplicate/superseding decisions will slip through.

Fix: specify the `existing_adrs[]` item schema. At minimum include `path`, `number`, `title`, `status`, `date`, `supersedes`, `related`, and a short first-heading/summary excerpt. Then require the conductor to read the full text of likely candidates before asking whether the new ADR is new/amends/supersedes.

### WARN: §8 understates decisions that affect writes and handoff behavior

`DESIGN.md:178-182` treats ledger scaffolding and escalation on non-test criteria as safe tuning. The test criterion behavior is already partly decided in `DESIGN.md:100-105`, and ledger scaffolding affects whether the skill creates extra files beyond the ADR. Leaving those as "tuning" invites implementation drift exactly where users will notice it.

Fix: pin the defaults in the design. For code-change ADRs: propose an automated-test-shaped criterion when absent; if the user rejects it, classify as `not-ready` or deliver the ADR without code-change handoff. For missing ledgers: create only the resolved ADR file by default, and create an index/ledger scaffold only after explicit user confirmation.

### NIT: the coordinated `orchestrate` edit list omits documentation and test wiring

`DESIGN.md:54-67` lists three sibling edits, but `orchestrate/SKILL.md:37-43` would also need its reference-file list updated to mention `references/spec-quality.md`. The design also says to run `rubric-drift.sh` in CI / before shipping, but the current skill has no tests directory or visible test runner hook.

Fix: include the `orchestrate/SKILL.md` reference update in the coordinated change, and specify the command or pre-ship hook that runs `skills/orchestrate/tests/rubric-drift.sh` so the guard is not merely advisory.

VERDICT: FIXES_REQUIRED
