# Review

## Findings

### BLOCKER: `ordered_plan` can still ignore the actual GOAP token dependencies

The core contract says dependency edges come from `requires_effects` matched against producer `effects` (`skill/references/goap-schema.md:18-25`) and synthesis must topo-sort by those edges (`skill/references/synthesis-contract.md:38-41`). The runnable validator does not enforce that. `planProblems` only checks whether the already-emitted `ordered_plan[*].depends_on` ids are known and earlier (`skill/scripts/orchestrate.workflow.js:181-184`); it never derives required producer ids from `plan.nodes[*].requires_effects` / `effects`.

A synthesized plan can therefore pass validation while being dependency-incorrect, for example: node B has `requires_effects:["data.table-exists"]`, node A has `effects:["data.table-exists"]`, but `ordered_plan` lists B first with `depends_on:[]`. That passes every current `planProblems` check because the missing edge was never validated. This undercuts the skill's central promise: a dependency-ordered GOAP plan.

Concrete fix: in `planProblems`, build a canonical `effectToken -> producer node id(s)` map from `plan.nodes`. For every `requires_effects` token on every node, require a producer or an explicit ledger/escalation for the missing token. When a producer exists, require that producer to appear before the consumer and be represented in `ordered_plan.depends_on` (directly, or document and validate a transitive-edge policy). If multiple producers remain for one token after dedup/canonicalization, require an explicit conflict or deterministic resolution.

### WARN: `spec_path` is documented as provenance, but the workflow never exposes it

`SKILL.md` now correctly tells the conductor to read a spec path and pass full text as `args.spec`, with `args.spec_path` separately for provenance (`skill/SKILL.md:79-92`). The workflow, however, only reads `args.spec` (`skill/scripts/orchestrate.workflow.js:17`) and never reads or mentions `args.spec_path`; `rg` finds `spec_path` only in `SKILL.md`.

That fixes the old "gate scores the path string" failure, but creates a provenance gap in the authoritative path flow. The GOAP schema requires spec-backed facts to cite `source:"spec"` with `ref.path` (`skill/scripts/orchestrate.workflow.js:43-47`), yet the fan-out agents receive only the spec text in `CHANGE REQUEST` (`skill/scripts/orchestrate.workflow.js:243-265`). If the conductor followed the new contract, agents cannot know the real spec path unless they infer or invent it.

Concrete fix: read `const specPath = args && args.spec_path`, include it in `provLine` or a separate prompt line for gate/derive/analyze, and tell agents to use it for `source:"spec"` refs. Also return it in the workflow result provenance, or merge it into `prov`, so the persisted plan and panel can audit spec citations.

### WARN: fact preservation is not fully identity-based on the ledger side

The r3 count-floor bug is mostly fixed: `planProblems` now iterates each input `source::fact` key (`skill/scripts/orchestrate.workflow.js:187-193`) and each input `open_assumptions` string (`skill/scripts/orchestrate.workflow.js:194-198`). The node-to-node preservation check is by `source::fact`, but the ledger escape hatch is only a substring search for the bare fact text:

`const factStr = k.split('::')[1]`
`factLedger.includes(factStr)`

That means `existing-code::user id is uuid` can be treated as preserved if a conflict/escalation merely mentions `user id is uuid` for a different source. The check no longer guarantees the stated identity, "each input `source::fact` ... must survive into the plan or a ledger" (`skill/references/synthesis-contract.md:63-68`).

Concrete fix: make ledger accounting use the same stable key as node preservation. Either structure `unresolved_facts` / conflicts / escalations to carry `{source, fact}` entries, or require a normalized `source::fact` marker and check that exact key instead of `factStr` substring inclusion.

### NIT: `goap-schema.md` still documents the old fact-loss invariant

`skill/references/goap-schema.md:155-159` says `planProblems` blocks when "all input `requires_existing_facts`" are dropped. That is the old r3 behavior, not the new intended identity-preservation rule documented in `skill/references/synthesis-contract.md:63-68` and partially implemented in `skill/scripts/orchestrate.workflow.js:185-198`.

Concrete fix: update the schema reference text to say every input `source::fact` and every input `open_assumptions` entry must survive into the synthesized nodes or be explicitly accounted for in the accepted ledgers.

## R3 Fix Verification

- Spec path/text: partially fixed. The conductor contract now passes full spec text, and gate/derive/analyze prompts defensively tell agents to read a bare path if one slips through (`skill/scripts/orchestrate.workflow.js:206-265`). The remaining issue is that `spec_path` is unused, so spec provenance is not actually available to agents.
- `planProblems` preservation: improved from the old count floor, but ledger matching is still not true `source::fact` identity, as noted above.
- Duplicate workstream ids: fixed. `goap-schema.md` documents uniqueness (`skill/references/goap-schema.md:80-83`), and the workflow blocks duplicate lane ids before fan-out (`skill/scripts/orchestrate.workflow.js:317-321`).

VERDICT: FIXES_REQUIRED
