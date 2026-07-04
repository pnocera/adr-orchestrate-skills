# Schemas & the normalized-token rule

These are the structured-output contracts for the workflow's agents. The **runnable source of
truth is `scripts/orchestrate.workflow.js`** (the schemas are inlined there and passed to
`agent(..., { schema })`); this file explains the fields and the rules an agent must follow. Keep
the two in sync — if you change a field here, change it in the script.

---

## The normalized precondition/effect token rule

Dependency edges between nodes are expressed as **effect tokens**, drawn from a shared namespace:

```
<workstream>.<fact-kebab>        e.g.  data.share-table-exists   api.share-endpoint-exists
```

- A node's `effects` are the tokens it **makes true**.
- A node's `requires_effects` are tokens it **needs another node to make true first** — these are the
  graph edges. Synthesis matches `requires_effects` ↔ `effects` to build the dependency DAG.
- `requires_effects` holds **effect tokens, not node ids** — Synthesis resolves each token to the
  node(s) that produce it. (The name is `requires_effects` precisely so this is unambiguous.)
- Independent agents will coin aliases (`api.endpoint-exists` vs `api.share-endpoint-added`). The
  Understand phase seeds an initial vocabulary; **Synthesis runs a mandatory canonicalization pass**
  (`synthesis-contract.md`) to merge them before sorting. Seeding alone is not enough.

**Preconditions are split by source** — this is the single most important modelling rule:

| Field | Meaning | Is it a graph edge? |
|---|---|---|
| `requires_effects` | depends on another node's effect | **yes** — feeds the topo-sort |
| `requires_existing_facts` | already true in repo/spec/env/human policy | **no** — recorded + evidenced, surfaced if unmet |
| `open_assumptions` | unresolved, needs a decision | **no** — surfaced in the assumptions log |

Modelling an already-true fact as a `requires_effects` token would make Synthesis report a valid plan
as "missing a dependency", or tempt an agent to fabricate a node just to satisfy the token. Don't.

---

## SPEC_QUALITY_SCHEMA (Phase 0/1)

```jsonc
{ "type": "object", "additionalProperties": false,
  "required": ["ok", "score", "gaps"],
  "properties": {
    "ok":       { "type": "boolean" },                 // false ⇒ workflow returns { blocked:true, gaps }
    "score":    { "type": "number", "minimum": 0, "maximum": 1 },  // 0..1 against the rubric
    "gaps":     { "type": "array", "items": { "type": "string" } },  // what the human must clarify
    "rationale":{ "type": "string" }
  } }
```
Rubric: the five dimensions are defined once in [`spec-quality.md`](./spec-quality.md) (the single
source of truth, also read by the `adr` skill). Do not restate them here — link, so they can't drift.

## WORKSTREAMS_SCHEMA (Phase 1) — an **object**, so the no-op route carries its reason

```jsonc
{ "type": "object", "additionalProperties": false,
  "required": ["route", "reason", "workstreams"],
  "properties": {
    "route":  { "enum": ["noop", "lanes"] },           // noop ⇒ no code change warranted; stop
    "reason": { "type": "string" },
    "workstreams": {
      "type": "array",                                 // 0 ⇒ use route:noop; 1..8 fan out. NO maxItems here —
      "items": {                                       //   the SCRIPT owns the >8 clamp so it can log the drops
        "type": "object", "additionalProperties": false,
        "required": ["id", "title", "rationale", "seeds", "scope"],
        "properties": {
          "id":        { "type": "string", "pattern": "^[a-z0-9]+(?:-[a-z0-9]+)*$" },  // kebab; effect-token namespace
          "title":     { "type": "string" },
          "rationale": { "type": "string" },
          "seeds":     { "type": "array", "minItems": 1, "items": { "type": "string" } },  // files/symbols — ungrounded lane is rejected
          "scope":     { "type": "string" }
        } } },
    "seed_vocabulary": { "type": "array", "uniqueItems": true,   // effect tokens the fan-out should reuse (reduces alias drift)
      "items": { "type": "string", "pattern": "^[a-z0-9-]+\\.[a-z0-9-]+$" } },
    "dropped_or_merged_lanes": { "type": "array", "items": { "type": "string" } }  // lanes merged to stay ≤8 (+ script-side clamp drops)
  } }
```

**Workstream `id`s must be unique** — each id is a lane's effect-token namespace *and* its fan-out
label. JSON Schema can't express property-level uniqueness across array items, so the script checks
`lanes.map(l => l.id)` for duplicates after derive and **blocks** on a collision (it would otherwise
merge unrelated tokens and make labels/resume-cache ambiguous).

## GOAP_NODES_SCHEMA (Phase 2) — what each fan-out agent returns

A derived lane is expected to yield work, so `nodes` is `minItems:1`; the orchestrator also does an
index-preserving check that **no lane silently returns null or empty** (which would drop a whole
workstream from synthesis) and blocks with the offending lane ids if so.

```jsonc
{ "type": "object", "additionalProperties": false, "required": ["nodes"],
  "properties": { "nodes": { "type": "array", "minItems": 1, "items": {
    "type": "object", "additionalProperties": false,
    "required": ["id","workstream","title","action","effects","test_to_write_first","evidence","risk"],
    "properties": {
      "id":         { "type": "string" },              // stable, unique, machine-readable
      "workstream": { "type": "string" },
      "title":      { "type": "string" },

      "requires_effects": { "type": "array", "uniqueItems": true,               // GRAPH EDGES (effect tokens)
        "items": { "type": "string", "pattern": "^[a-z0-9-]+\\.[a-z0-9-]+$" } },
      // source-specific, fully TYPED ref (oneOf by source). existing-code adds content_hash to its
      // ref's required list on a DIRTY run so the provenance lens can check drift.
      "requires_existing_facts": { "type": "array", "items": { "oneOf": [
        { "type":"object","additionalProperties":false,"required":["fact","source","ref"],
          "properties":{ "fact":{"type":"string"}, "source":{"const":"existing-code"},
            "ref":{"type":"object","additionalProperties":false,"required":["path","lines"],  // +content_hash when dirty
              "properties":{"path":{"type":"string"},"lines":{"type":"string"},"symbol":{"type":"string"},"content_hash":{"type":"string","pattern":"^sha256:[0-9a-f]{64}$"}}} } },
        { "type":"object","additionalProperties":false,"required":["fact","source","ref"],
          "properties":{ "fact":{"type":"string"}, "source":{"const":"spec"},
            "ref":{"type":"object","additionalProperties":false,"required":["path"],
              "properties":{"path":{"type":"string"},"section":{"type":"string"},"lines":{"type":"string"}}} } },
        { "type":"object","additionalProperties":false,"required":["fact","source","ref"],
          "properties":{ "fact":{"type":"string"}, "source":{"const":"human"},
            "ref":{"type":"object","additionalProperties":false,"required":["answer_id","at"],
              "properties":{"answer_id":{"type":"string"},"at":{"type":"string"}}} } },
        { "type":"object","additionalProperties":false,"required":["fact","source","ref"],
          "properties":{ "fact":{"type":"string"}, "source":{"const":"external"},
            "ref":{"type":"object","additionalProperties":false,"required":["url","version","retrieved"],
              "properties":{"url":{"type":"string"},"version":{"type":"string"},"retrieved":{"type":"string"}}} } }
      ] } },
      "open_assumptions": { "type": "array", "items": { "type": "string" } },

      "action":  { "type": "string" },
      "effects": { "type": "array", "minItems": 1, "uniqueItems": true,          // normalized tokens made true
        "items": { "type": "string", "pattern": "^[a-z0-9-]+\\.[a-z0-9-]+$" } },

      "test_to_write_first": {
        "type": "object", "additionalProperties": false, "required": ["target","kind","description"],
        "properties": {
          "target":      { "type": "string" },         // e.g. tests/api/shares_test.rs::create_share_returns_201
          "kind":        { "enum": ["unit","integration","e2e"] },
          "description": { "type": "string" } } },

      "evidence": { "type": "array", "minItems": 1, "items": {   // REQUIRED — how the agent knows this is real
        "type": "object", "additionalProperties": false,
        "required": ["path","lines"],                  // + "content_hash" is added to required on a DIRTY-worktree run
        "properties": {                                //   (the script builds the schema with goapNode(); dirty ⇒ hash mandatory)
          "path":   { "type": "string" },
          "symbol": { "type": "string" },
          "lines":  { "type": "string" },              // e.g. L44-71
          "content_hash": { "type": "string", "pattern": "^sha256:[0-9a-f]{64}$" },  // `sha256:<hex>` of cited lines in the working tree — REQUIRED when dirty (compute cmd in SKILL.md)
          "note":   { "type": "string" } } } },

      "risk":     { "enum": ["low","med","high"] },     // → provenance tiering + optional low-risk exit
      "estimate": { "type": "string" }                  // optional T-shirt
    } } } } }
```

## SYNTHESIZED_PLAN_SCHEMA (Phase 3)

`nodes` carries the **full canonicalized GOAP nodes** — the **strict** variant of the node schema,
which *additionally* requires `requires_effects`, `requires_existing_facts`, and `open_assumptions`
(so canonicalization + provenance audit trails are never dropped at synthesis). `ordered_plan` is
*only* the id + dependency ordering that references them. Both are `minItems:1`. Without `nodes` the
persisted plan would be a bare edge list the Codex panel and the human cannot audit.

Beyond the schema, the workflow runs a **cross-reference validation** (`planProblems`) and does one
corrective synthesis pass, then blocks, if any of these hold. **All matching is EXACT** (canonical
token / node id / `source::fact`), never a JSON substring search:
- **structure** — `nodes` empty; duplicate node ids; `ordered_plan` id-set ≠ `nodes` id-set; a
  `depends_on` id that doesn't exist or isn't ordered earlier;
- **semantic edges** (the central promise) — every `requires_effects` token on a node must be
  produced by exactly one *other* node whose id is in the consumer's `depends_on` and ordered
  earlier; a token with no producer must be in `unresolved_dependencies` or an escalation naming that
  consumer; multiple producers require a `conflicts` entry naming ≥2 of them;
- **node + effect preservation** — every *input* fan-out node must survive in `nodes`, map through a
  *validated* `node_merges` entry, or be listed in `dropped_nodes` with a reason (a node can't just
  vanish); and each of its `effects` must survive on the surviving node/merge target;
- **`node_merges` validity** — `into` must be a surviving node; `from` must be non-empty; every
  `from` id must be an actual fan-out **input** id, mapped at most once, and *absent* from `nodes` (a
  real merge removes the source); an invalid mapping is flagged and does not redirect preservation;
- **dependency-EDGE preservation** — each *input* edge `(consumer id, canonical token)` must survive
  on that node (or its validated `node_merges` target) or be recorded in `unresolved_dependencies` by
  exact `consumer_id + token` (the *original* consumer). A producer-side `effects` entry does **not**
  count, so Synthesis cannot erase a consumer's dependency while keeping the producer;
- **preservation by identity** — every input `requires_existing_facts` (`source::fact`) survives into
  the plan or the structured `unresolved_facts` ledger (matched by `source::fact`); every input
  `open_assumptions` survives in a node's `open_assumptions` or top-level `assumptions`;
- **escalation consistency** — every `ESCALATE:` conflict has an `escalations` entry whose `nodes`
  shares an exact id with the conflict.

The schema can't express set-equality, ordering, or token-edge matching — this closes that gap.

```jsonc
{ "type": "object", "additionalProperties": false,
  "required": ["nodes","ordered_plan","alias_map","node_merges","dropped_nodes","conflicts",
               "unresolved_facts","unresolved_dependencies","assumptions","escalations"],
  "properties": {
    "nodes": { "type": "array", "minItems": 1, "items": { /* STRICT GOAP node (facts+assumptions required) */ } },
    "ordered_plan": { "type": "array", "minItems": 1, "items": {  // id + dep order, references `nodes`
      "type": "object", "additionalProperties": false,
      "required": ["id","depends_on"],
      "properties": { "id": { "type": "string" }, "depends_on": { "type": "array", "items": { "type": "string" } } } } },
    "alias_map":    { "type": "array", "items": {        // canonicalization audit trail
      "type": "object", "additionalProperties": false, "required": ["canonical","aliases"],
      "properties": { "canonical": { "type": "string" }, "aliases": { "type": "array", "items": { "type": "string" } } } } },
    "conflicts":    { "type": "array", "items": {        // each with its resolution (or ESCALATE)
      "type": "object", "additionalProperties": true, "required": ["kind","nodes","resolution"],
      "properties": { "kind": { "type": "string" }, "nodes": { "type": "array", "items": { "type": "string" } }, "resolution": { "type": "string" } } } },
    "node_merges": { "type": "array", "items": {         // dedup record so edge preservation can follow a renamed consumer
      "type": "object", "additionalProperties": false, "required": ["from","into"],
      "properties": { "from": { "type": "array", "items": { "type": "string" } }, "into": { "type": "string" } } } },
    "dropped_nodes": { "type": "array", "items": {       // fan-out nodes rejected outright — so a node never vanishes silently
      "type": "object", "additionalProperties": false, "required": ["id","reason"],
      "properties": { "id": { "type": "string" }, "reason": { "type": "string" } } } },
    "unresolved_facts": { "type": "array", "items": {   // structured {source,fact,reason} — matched by source::fact
      "type": "object", "additionalProperties": false, "required": ["source","fact","reason"],
      "properties": { "source": { "enum": ["existing-code","spec","human","external"] }, "fact": { "type": "string" }, "reason": { "type": "string" } } } },
    "unresolved_dependencies": { "type": "array", "items": {  // dropped dependency EDGES — matched by exact consumer_id+token
      "type": "object", "additionalProperties": false, "required": ["consumer_id","token","reason"],
      "properties": { "consumer_id": { "type": "string" }, "token": { "type": "string" }, "reason": { "type": "string" } } } },
    "assumptions":  { "type": "array", "items": { "type": "string" } },       // merged open_assumptions
    "escalations":  { "type": "array", "items": {        // human-decision requests — non-empty ⇒ stop before the panel
      "type": "object", "additionalProperties": false, "required": ["kind","question"],
      "properties": { "kind": { "type": "string" }, "question": { "type": "string" }, "context": { "type": "string" },
        "nodes": { "type": "array", "items": { "type": "string" } } } } }  // exact-id link to the conflict it resolves
  } }
```

**`escalations` is the blocking route.** When Synthesis hits an unresolvable conflict, an ambiguous
token it cannot safely merge, or a plan-blocking unmet fact, it adds an `escalations` entry (and, for
a conflict, a matching `conflicts` entry with `resolution:"ESCALATE: …"`). The workflow returns
`needs_human` when `escalations` is non-empty and the conductor **stops before the Codex panel** to
get the decision — it does not churn re-synthesis rounds over a question only a human can answer.

Cycles in the dependency graph are **not** silent: Synthesis reports them as a `conflict` of
`kind:"cycle"` with the offending node ids and a proposed break.
