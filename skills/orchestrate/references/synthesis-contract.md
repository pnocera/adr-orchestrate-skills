# Synthesis contract (Phase 3, the barrier)

Synthesis is the one place all GOAP nodes are needed together. It is **not** a concatenation — it
reconciles. It runs these steps in order and emits a `SYNTHESIZED_PLAN` (schema in
`goap-schema.md`). On a re-run (round ≥ 1) it is additionally given the prior round's Codex review
files and must address their findings while re-emitting.

## 1. Canonicalize tokens (mandatory)

Independent fan-out agents coin aliases for the same fact. Before any sorting:
- Merge alias effect/precondition tokens (`api.endpoint-exists` ≡ `api.share-endpoint-added`) to a
  single canonical token.
- **Reject** ambiguous or overly-broad tokens (e.g. a bare `exists`) — request a retry / human
  clarification rather than guessing.
- Preserve the mapping in `alias_map` so the merge is auditable.
- When two tokens **cannot** be safely merged, do not force it — record both and surface the
  ambiguity as a `conflict`.

## 2. Dedup

Collapse identical/overlapping **actions** across workstreams into one node (union their evidence and
effects; keep the strictest test target). Two lanes independently "add the shares table" is one node.
Record every merge in `node_merges {from, into}` (the `from` ids are removed; `into` survives and
carries the unioned effects). A fan-out node you reject outright goes in `dropped_nodes {id, reason}`.
**No input node may just disappear** — it survives, merges, or is a recorded drop; and its `effects`
survive on the surviving node.

## 3. Reconcile conflicts (explicit, logged)

For each incompatibility, emit a `conflict { kind, nodes, resolution }`:
- **migration-ordering** — two migrations that must not reorder.
- **ownership** — two lanes both claim to own the same file/module/endpoint.
- **contradictory-assumption** — lanes assume mutually exclusive facts.
- **tradeoff** — security-vs-UX (or perf-vs-simplicity) tension that needs a decision.
Resolve it if the resolution is unambiguous; otherwise set `resolution:"ESCALATE: …"` **and add a
matching `escalations` entry** (`{kind, question, context}`). An ambiguous token you cannot safely
merge (step 1) and a plan-blocking fact with no evidence (step 4) also produce `escalations` entries.
Never resolve silently. When `escalations` is non-empty the workflow returns `needs_human` and the
conductor stops **before** the Codex panel to get the human decision — it does not churn re-synthesis
rounds over a question only a human can answer.

## 4. Topo-sort — by edges only

Build the DAG from `requires_effects` ↔ `effects` (**canonicalized**) and output nodes in dependency
order into `ordered_plan`, each with its resolved `depends_on` node ids.
- **Every `requires_effects` token must resolve to a producer**: exactly one *other* node whose
  `effects` contains that token, whose id appears in the consumer's `depends_on`, and which is
  ordered **earlier**. A token with no producer is not a silent gap — record **that consumer's edge**
  in `unresolved_dependencies` as `{consumer_id, token, reason}`, or add an escalation whose `nodes`
  names the consumer (per-consumer, not per-token — each affected consumer needs its own entry). Two
  producers for one token ⇒ record a `conflicts` entry naming ≥2 of them. (`planProblems` enforces all
  of this and blocks otherwise.)
- `requires_existing_facts` are **not** edges — a fact with matching evidence is satisfied; one you do
  not carry forward goes to `unresolved_facts` as a structured `{source, fact, reason}` (same
  source+fact as the input, so preservation is checked by identity — not a substring).
- `open_assumptions` from all nodes are merged into `assumptions`.
- **Cycles are not silent:** emit them as a `conflict { kind:"cycle", nodes, resolution }` with a
  proposed break (usually: split one node so its two effects land on different sides of the cycle).

## Human answers on a resume

When a prior run returned `needs_human`, the conductor re-invokes with `args.humanAnswers`. These
feed **only this synthesis step** (not derive/fan-out), so the resume keeps those phases cached and
the phase that raised the escalation is the phase that settles it. Apply each answer as a settled
decision and resolve the matching escalation with it — do **not** re-raise the same escalation.

## Output & validation

`{ nodes, ordered_plan, alias_map, node_merges, dropped_nodes, conflicts, unresolved_facts,
   unresolved_dependencies, assumptions, escalations }`.

- `nodes` carries the **full canonicalized GOAP nodes** (every field, including `requires_effects`,
  `requires_existing_facts`, `open_assumptions`). `ordered_plan` is only the id + `depends_on`
  ordering that references them — the plan must stay reviewable, not collapse to a bare edge list.
- The workflow enforces **cross-reference invariants** the schema can't (`planProblems`): non-empty
  `nodes`; unique ids; `ordered_plan` id-set == `nodes` id-set; every `depends_on` exists and is
  ordered earlier; every `requires_effects` token resolves to a producer edge (§4). It also enforces:
  - **node + effect preservation** — every input fan-out node survives in `nodes`, maps through a
    *validated* merge, or is in `dropped_nodes {id, reason}`; and each of its `effects` survives on the
    surviving node/merge target. A leaf implementation task can't silently disappear;
  - **`node_merges` validity** — `into` is a surviving node and every `from` id is absent from `nodes`
    (a real merge removes the source); an invalid mapping is flagged and does not redirect preservation;
  - **dependency-EDGE preservation** — each *input* edge `(consumer id, canonical token)` must survive
    on that node (or its validated `node_merges` target), or be recorded in `unresolved_dependencies`
    by exact `consumer_id + token` (the original consumer). A producer-side `effects` entry does **not**
    count — Synthesis cannot erase a consumer's dependency while keeping the producer, and it can't hide
    a drop behind a set-level "token appears somewhere";
  - **preservation by identity** — every input `requires_existing_facts` (`source::fact`) survives
    into the plan *or* the structured `unresolved_facts` ledger; every input `open_assumptions`
    survives in a node's `open_assumptions` or top-level `assumptions`; a partial drop fails;
  - **escalation consistency** — every conflict resolved `ESCALATE:` must have an `escalations` entry
    whose `nodes` shares an exact id with the conflict, so a human-blocking conflict cannot slip past
    `needs_human` into the panel.

  Record every dedup/rename in `node_merges` ({from,into}) so the verifier can follow a consumer whose
  id changed. All the above matching is by exact canonical token / node id / `source::fact` — never a
  substring search.

  On any violation it runs **one corrective synthesis pass**, then blocks — a self-inconsistent plan
  never reaches the panel.
- The conductor **persists the plan to a durable artifact** (`reviews/<run>-plan-r<round>.json`)
  before the Codex panel — the panel reviews the file, not an in-memory value.

The conductor hands the plan artifact, plus the provenance table and the per-lens verdicts, to the
human as the ratifiable package — the human writes the plan of record.
