# Review

## Findings

### BLOCKER: The synthesized plan can legally drop the GOAP node payload

`SYNTHESIZED_PLAN_SCHEMA` only requires each `ordered_plan` item to contain `id` and `depends_on`, with `additionalProperties:true` (`skill/scripts/orchestrate.workflow.js:92-100`, `skill/references/goap-schema.md:126-135`). `synthesis-contract.md:45-48` repeats the same thin output shape. A valid synthesis result can therefore contain only node ids and dependency edges while omitting `action`, `effects`, `test_to_write_first`, `evidence`, `risk`, `requires_existing_facts`, and `open_assumptions`.

That breaks the core promise in `skill/SKILL.md:161-164` and `critique-lenses.md:39-48`: the conductor and Codex panel need a dependency-ordered TDD plan with evidence that can be audited. With the current schema, Phase 4 can receive a formally valid but non-reviewable plan.

Recommended fix: make the synthesized output carry the full normalized node data. Either require each `ordered_plan` entry to be a full GOAP node plus `depends_on`, or add a required `nodes_by_id`/`nodes` object containing the full canonicalized nodes and require `ordered_plan` ids to reference it. If Phase 5 promises a provenance table, add that as a required output artifact too.

### BLOCKER: Phase 4 has no concrete plan artifact for Codex to review

The workflow returns `{ plan, workstreams, provenance, node_count }` in memory (`skill/scripts/orchestrate.workflow.js:223`), and `skill/SKILL.md:89-90` only says to record script/run/review/provenance state. Nothing tells the conductor to persist the synthesized plan. But the lens template requires a path to "the plan artifact" (`skill/references/critique-lenses.md:39-48`), and `codex_session.sh review` only tells Codex to read an instructions file and write a review file; it cannot see an in-memory Workflow return.

Recommended fix: after every synthesis round, write a durable artifact such as `reviews/<run>-plan-r<round>.json` or `.md` containing the full synthesized plan, workstreams, provenance, node count, alias map, conflicts, unresolved facts, assumptions, and full node evidence. Store that path in the state file and use it in every lens instruction. Re-synthesis after `FIXES_REQUIRED` should write a new round-specific artifact before re-review.

### BLOCKER: The Codex DONE-poll fallback is not executable with the real helper

`skill/SKILL.md:116-117` says to recover `{sock, pane}` from `codex_session.sh list` and then poll `wezterm cli get-text` for `^DONE`. The actual helper does not expose either value: `cmd_list` prints only `<session> ALIVE` or `<session> dead` (`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh:362-368`). Meanwhile `cmd_review` still treats a non-empty review file as completion (`codex_session.sh:330-341`), which is exactly the partial-file race the skill is trying to avoid.

Recommended fix: either patch `codex_session.sh list` to print `session`, `status`, `sock`, `pane`, and `cwd`, or change the skill instructions to source the deterministic state file (`${CODEX_SESSION_STATE_DIR:-/tmp/codex-sessions}/orchestrate-<run>-<lens>-r<round>.env`) and poll `SOCK`/`PANE` from there. The preferred upstream fix remains changing `cmd_review` itself to wait for `^DONE`/`Worked for` before exiting or closing.

### BLOCKER: Human-blocking synthesis conflicts have no blocking route

`synthesis-contract.md:12-17` says ambiguous or overly broad tokens should be rejected and routed to retry or human clarification. `synthesis-contract.md:31-32` also says unresolved conflicts should use `resolution:"ESCALATE: ..."` so the conductor routes them to the human. The runnable workflow has no such route: `SYNTHESIZED_PLAN_SCHEMA` has only plan fields (`skill/scripts/orchestrate.workflow.js:92-120`), the workflow always returns `{ plan, ... }` after synthesis (`skill/scripts/orchestrate.workflow.js:219-223`), and the Phase 4 loop in `skill/SKILL.md:120-132` goes directly into Codex reviews.

The result is a plan that can contain an `ESCALATE` conflict or ambiguous token problem but still proceeds into critique/re-synthesis, likely churning until `MAX_ROUNDS` instead of asking the human for the missing decision.

Recommended fix: add an explicit blocking contract for synthesis, for example `{ blocked:true, gaps:[...] }` or `{ plan, needs_human:[...] }`, and update `SKILL.md` so the conductor stops before the Codex panel whenever Synthesis reports `ESCALATE`, blocking unresolved facts, or an ambiguous-token rejection. Human answers should be recorded in state and passed into the next synthesis run.

### WARN: Resume uses an ambiguous run id

`skill/SKILL.md:57-58` defines `run=$(date +%Y%m%d-%H%M%S)` as the unique id for session names and the state file. Later the state file stores `runId` (`skill/SKILL.md:89-90`), and resume uses `resumeFromRunId: <runId from the state file>` (`skill/SKILL.md:145-154`). That conflates the audit/session slug with the Workflow engine's run id. If the conductor persists the timestamp and passes it to `resumeFromRunId`, caching will be invalid or the resume call will fail, so Understand/Fan-out will not reliably be cached as promised.

Recommended fix: distinguish `auditRunId` from `workflowRunId`. Persist the actual id/handle returned by the Workflow invocation as `workflowRunId`, use only that for `resumeFromRunId`, and keep the timestamp slug for filenames/session names. If the Workflow surface does not expose a resumable id, say so and make the documented path a fresh rerun.

### WARN: Dirty-worktree citation hashes are promised but not enforced

Dirty runs require per-citation `content_hash` so the provenance lens can compare cited ranges against the captured patch (`skill/SKILL.md:61-65`, `skill/references/critique-lenses.md:26-29`). In the runnable schema, `content_hash` is optional (`skill/scripts/orchestrate.workflow.js:76-82`; `skill/references/goap-schema.md:112-119`). The prompt asks for hashes when `prov.dirty` is true (`skill/scripts/orchestrate.workflow.js:160-164`), but a fan-out response without hashes still validates.

Recommended fix: use a dirty-run variant of `GOAP_NODES_SCHEMA` that adds `content_hash` to each evidence item's `required` list, or add a post-agent validation step that blocks/retries fan-out when `prov.dirty` and any evidence item lacks `content_hash`.

### WARN: Existing-fact provenance is too loose to support the stated audit

`requires_existing_facts.ref` is just `{ type:"object", additionalProperties:true }` (`skill/scripts/orchestrate.workflow.js:56-63`; `skill/references/goap-schema.md:91-99`). The docs and prompt describe source-specific required shapes, but the schema accepts `{}` for any source. That makes `synthesis-contract.md:38-40` ambiguous: every existing fact technically has a `ref`, but it may not contain evidence sufficient to decide whether the fact is satisfied or belongs in `unresolved_facts`.

There is also a naming drift against the design example: `DESIGN.md:98-100` uses an `evidence` field inside `requires_existing_facts`, while the implemented schema uses `ref`. The later prose in the design says `ref`, so this is not fatal, but it is a source of likely implementation mistakes.

Recommended fix: define source-specific `ref` schemas with `oneOf`/`if` branches: `existing-code` requires `path` and `lines` (plus optional `symbol`), `spec` requires `path` and `section` or lines, `human` requires `answer_id` and `at`, and `external` requires `url`, `version`, and `retrieved`. Standardize the field name across design/docs, preferably `ref` if that is the intended contract.

### WARN: The normalized-token contract is mostly prose-only

The normalized-token rule requires tokens like `<workstream>.<fact-kebab>` and says Understand seeds the initial vocabulary (`skill/references/goap-schema.md:10-25`). The runnable schemas do not enforce token patterns, uniqueness, or workstream/id format (`skill/scripts/orchestrate.workflow.js:28-44`, `46-90`), and `WORKSTREAMS_SCHEMA` has no field for a seeded vocabulary. Fan-out agents only receive the lane id and a prose reminder (`skill/scripts/orchestrate.workflow.js:154-170`).

Recommended fix: add schema constraints where practical: `id` and workstream ids should use a kebab-case pattern, `effects` and `requires_effects` should use a `<namespace>.<fact-kebab>` pattern with `uniqueItems:true`, and `WORKSTREAMS_SCHEMA` should include an optional or required seeded token vocabulary that is passed into `analyzePrompt`. If seeded vocabulary is intentionally not implemented, remove that promise from the docs and rely explicitly on synthesis canonicalization.

### NIT: The >8 workstream clamp is unreachable as written

`WORKSTREAMS_SCHEMA` caps `workstreams` with `maxItems:8` (`skill/scripts/orchestrate.workflow.js:32-33`), so the defensive clamp at `skill/scripts/orchestrate.workflow.js:204-208` should never see more than eight lanes if schema validation is working. The docs also mention dropped/merged lanes, but `dropped_or_merged_lanes` is optional and there is no executable path that records script-side drops.

Recommended fix: choose one behavior. If the agent should pre-merge to eight, keep `maxItems:8`, require or strongly validate `dropped_or_merged_lanes` when relevant, and remove the unreachable clamp. If the script should own clamping/logging, remove `maxItems:8` and let the script slice plus record dropped lane ids.

### NIT: A malformed `route:"lanes"` response with zero workstreams is reported as a no-op

If the derive step returns `route:"lanes"` with an empty `workstreams` array, the script returns `{ noop:true, reason:'route=lanes but no grounded workstreams were produced' }` (`skill/scripts/orchestrate.workflow.js:204-209`). That is not a real no-op; it is an invalid grounded-analysis result.

Recommended fix: return `{ blocked:true, gaps:[...] }` for this case so the conductor can surface the derive failure instead of reporting "no code change warranted."

VERDICT: FIXES_REQUIRED
