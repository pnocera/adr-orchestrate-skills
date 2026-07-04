# Review

## Findings

### BLOCKER: documented spec-file input can be evaluated as a literal path

`SKILL.md:82-85` and `skill/scripts/orchestrate.workflow.js:12` document `args.spec` as either a path or text, but the workflow never resolves a path before the spec-quality gate. The script just assigns `const spec = args && args.spec` (`skill/scripts/orchestrate.workflow.js:17`) and interpolates it into `gatePrompt` (`skill/scripts/orchestrate.workflow.js:196-204`), `derivePrompt` (`skill/scripts/orchestrate.workflow.js:206-224`), and `analyzePrompt` (`skill/scripts/orchestrate.workflow.js:226-247`). The gate prompt does not tell the agent that the value may be a file path or that it must read it.

That means the documented invocation can pass a perfectly valid ADR path and have Phase 0 score only the string `/path/to/adr.md` as the change request, producing false gaps or a plan grounded in the path name rather than the spec contents. This is especially risky because the gate runs before any later code-survey prompt that might incidentally cause a file read.

Concrete fix: make one side authoritative. Prefer having the conductor read spec files and pass `{ spec_text, spec_path }`, or have the workflow resolve path-like `args.spec` before building prompts if the engine exposes filesystem reads. At minimum, update every prompt that receives `spec` to say: "If this value is a path, read that file first and use its contents as the change request," and update `SKILL.md` so the invocation cannot accidentally pass an unread path.

### WARN: `planProblems` still allows partial fact loss and all assumption loss

The r2 issue asked for the synthesized payload to preserve the precondition/assumption audit trail. The strict synthesized node schema now requires the three arrays (`skill/scripts/orchestrate.workflow.js:66-77`, `skill/scripts/orchestrate.workflow.js:129-135`), but the preservation check is only a count floor for existing facts:

`skill/scripts/orchestrate.workflow.js:185-187` compares total input facts with total output facts and only blocks when `inFacts > 0 && outFacts === 0`. A synthesis result that keeps one existing fact and drops every other `requires_existing_facts` entry passes. A result that drops every input `open_assumptions` entry also passes, because `planProblems` never compares them at all.

This contradicts the stronger contract in `skill/references/synthesis-contract.md:60-66`, which says full nodes keep `requires_existing_facts` and `open_assumptions` and that no input `requires_existing_facts` is silently dropped. It also weakens the provenance panel, because the persisted plan is the only artifact the panel reviews; a fact or assumption lost before persistence is not auditable later.

Concrete fix: compare preservation by identity, not just by non-zero count. Build stable keys for input facts from `{fact, source, ref}` and require each key to appear in the synthesized nodes or in an explicit drop/resolution ledger such as `unresolved_facts`, `conflicts`, or `escalations`. Do the same for input `open_assumptions`, requiring each to appear in synthesized node assumptions, top-level `assumptions`, or an explicit resolved/escalated record. Run the same one-pass corrective retry on violations.

### WARN: duplicate workstream ids remain schema-valid

Workstream ids define the effect-token namespace (`skill/references/goap-schema.md:68`, `skill/scripts/orchestrate.workflow.js:217-219`) and are also used in fan-out labels (`skill/scripts/orchestrate.workflow.js:303-304`). The schema only validates each id's shape (`skill/scripts/orchestrate.workflow.js:105-121`); it does not enforce uniqueness by id, and the post-derive checks only block zero lanes and clamp above eight (`skill/scripts/orchestrate.workflow.js:288-299`).

If the derive agent emits two lanes with the same id, both agents share the same namespace and label. That can merge unrelated effect tokens, make logs/reviews ambiguous, and potentially interact badly with resume caching because the fan-out call labels are no longer unique.

Concrete fix: after deriving lanes and before fan-out, check `lanes.map(l => l.id)` for duplicates and return `{ blocked:true, gaps:[...] }` or run one bounded derive correction pass. Also document id uniqueness in `goap-schema.md`; JSON Schema cannot express property-level uniqueness without a custom validator.

## R2 Verification

The four explicit r2 claims are mostly reflected in the current files:

- `humanAnswers` now only feed `synthesizePrompt` (`skill/scripts/orchestrate.workflow.js:249-278`, `skill/scripts/orchestrate.workflow.js:310-316`) and no longer perturb derive/fan-out prompts.
- `nodes` and `ordered_plan` now have `minItems:1`, and `planProblems` covers empty nodes, duplicate node ids, duplicate ordered-plan ids, dangling ordered-plan ids, missing ordered-plan entries, and forward dependencies (`skill/scripts/orchestrate.workflow.js:129-188`).
- synthesized `nodes` use the strict node schema requiring `requires_effects`, `requires_existing_facts`, and `open_assumptions` (`skill/scripts/orchestrate.workflow.js:66-77`, `skill/scripts/orchestrate.workflow.js:133-135`).
- `requires_existing_facts.ref` is source-specific and typed, with dirty-run `content_hash` required for `existing-code` refs (`skill/scripts/orchestrate.workflow.js:27-64`).

The remaining blockers/warnings above are the gaps that still keep the skill from being ready.

VERDICT: FIXES_REQUIRED
