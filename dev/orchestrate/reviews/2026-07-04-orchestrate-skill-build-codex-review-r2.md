# Review

## Findings

### BLOCKER: `needs_human` answers never reach the synthesis step that raised them

`SKILL.md:91-94` and `SKILL.md:170-171` say that when Synthesis returns `needs_human`, the conductor records the answers and re-invokes the workflow with `args.humanAnswers` so Synthesis can settle the escalation. The runnable script reads `humanAnswers` (`skill/scripts/orchestrate.workflow.js:19`) but only injects them through `answersBlock` into the derive and fan-out prompts (`skill/scripts/orchestrate.workflow.js:149-150`, `163-164`, `183-184`). `synthesizePrompt` never receives them (`skill/scripts/orchestrate.workflow.js:206-230`).

That means the only phase that can resolve an unresolvable synthesis conflict, ambiguous token, or plan-blocking unmet fact cannot see the human decision. In the common resume path it will likely emit the same `escalations` again; worse, because `answersBlock` changes the derive/analyze prompts, the run can also invalidate the "only Synthesize re-runs" cache promise in `SKILL.md:150` and `SKILL.md:175`.

Concrete fix: pass `humanAnswers` directly into `synthesizePrompt` and include them in the synthesis instructions as settled decisions/refs. Keep them out of derive/analyze on the resume path unless the conductor deliberately marks the round as a fresh analysis round, or split the behavior explicitly.

### BLOCKER: The synthesized plan can still validate after dropping the actual plan

The workflow correctly blocks when fan-out produces zero nodes (`skill/scripts/orchestrate.workflow.js:257-258`), but `SYNTHESIZED_PLAN_SCHEMA` then accepts empty `nodes` and empty `ordered_plan` arrays (`skill/scripts/orchestrate.workflow.js:106-143`; `skill/references/goap-schema.md:142-162`). It also does not require unique node ids, does not require every `ordered_plan.id` to exist in `nodes`, and does not require every canonical node to appear exactly once in `ordered_plan`.

A schema-valid synthesis result can therefore be:

```json
{"nodes":[],"ordered_plan":[],"alias_map":[],"conflicts":[],"unresolved_facts":[],"assumptions":[],"escalations":[]}
```

even after non-empty fan-out. A less obvious bad result can keep some canonical nodes but omit others, duplicate ids, or point `depends_on` at ids that do not exist. That reintroduces the core failure from r1 in a different form: the persisted artifact can be formally valid while not being a reviewable dependency-ordered plan.

Concrete fix: add post-synthesis validation before returning `base`: require at least one canonical node, unique node ids, `ordered_plan` ids equal to the canonical node id set, and every `depends_on` id to exist and precede the dependent node. Use schema constraints where possible (`minItems`, node id pattern), but do the cross-reference/set checks in script code and retry/block on failure.

### WARN: "Full canonicalized node" still does not require the precondition and assumption fields

The docs now promise that synthesized `nodes` carry the full GOAP node payload, including facts and assumptions (`skill/references/goap-schema.md:137-140`; `skill/references/synthesis-contract.md:53-55`). The schema used for both fan-out and synthesized nodes still only requires `id`, `workstream`, `title`, `action`, `effects`, `test_to_write_first`, `evidence`, and `risk` (`skill/scripts/orchestrate.workflow.js:27-70`). A synthesized node can omit `requires_effects`, `requires_existing_facts`, and `open_assumptions` and still validate.

That omission matters more at synthesis than fan-out: `ordered_plan.depends_on` preserves node-level ordering, but dropping the original `requires_effects` tokens loses the canonicalization audit trail; dropping `requires_existing_facts` removes the source assertions the provenance lens is supposed to verify; dropping `open_assumptions` makes the top-level assumptions log non-auditable back to nodes.

Concrete fix: use a stricter synthesized-node schema, or make the base GOAP schema require these arrays with `default`/empty-array semantics. At minimum, require `requires_effects`, `requires_existing_facts`, and `open_assumptions` in `SYNTHESIZED_PLAN_SCHEMA.nodes` and add a post-check that synthesis did not discard non-empty input facts/assumptions.

### WARN: Existing-fact provenance is still key-only and dirty-run refs remain unauditable

The source-specific `ref` validation added for `requires_existing_facts` only requires property names under `ref` (`skill/scripts/orchestrate.workflow.js:39-46`; `skill/references/goap-schema.md:99-105`). It does not type those fields, so `{"path":null,"lines":{}}` is valid for an `existing-code` fact. It also does not require a `content_hash` for dirty-worktree existing-code refs, even though the provenance lens audits both `evidence` and `requires_existing_facts` (`skill/references/critique-lenses.md:22`) and dirty runs require every citation to be hash-checkable before audit (`skill/references/critique-lenses.md:26-29`).

The r1 `{}` hole is mostly closed, but the contract still accepts refs that cannot actually support the stated audit, especially on dirty worktrees where an existing-code fact may point to lines that drifted after the patch snapshot.

Concrete fix: replace the generic `ref: { type:"object", additionalProperties:true }` plus key-only `allOf` with source-specific object schemas that type the required fields. For `existing-code`, require string `path`, string `lines`, optional string `symbol`, and, when `dirty`, string `content_hash`; for `spec`, require a path plus section or line range; for `human` and `external`, type the required ids/timestamps/URLs.

## Prior r1 Verification

The durable plan artifact instruction is now present in `SKILL.md:98-105`. The Codex completion fallback now correctly uses the helper's state file rather than relying on `codex_session.sh list` for socket/pane data (`SKILL.md:121-139`), matching the real helper behavior in `/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:179-185` and `362-368`. The `auditRun`/`workflowRunId` distinction is fixed in `SKILL.md:61-63`, `103-105`, and `165-178`. The >8 workstream clamp is now reachable because the schema no longer caps the array before script-side clamping, and `route:"lanes"` with zero workstreams now returns `blocked` instead of `noop` (`skill/scripts/orchestrate.workflow.js:82-99`, `240-249`).

VERDICT: FIXES_REQUIRED
