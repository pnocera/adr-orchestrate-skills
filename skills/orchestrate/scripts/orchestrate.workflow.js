export const meta = {
  name: 'orchestrate-plan',
  description: 'Derive workstreams, fan out code-grounded GOAP analysis, synthesize a TDD plan',
  phases: [
    { title: 'Understand', detail: 'spec-quality gate + derive workstreams from real code' },
    { title: 'Fan-out', detail: 'one code-grounded analysis agent per workstream → GOAP nodes' },
    { title: 'Synthesize', detail: 'canonicalize → dedup → reconcile → topo-sort' },
  ],
}

// ── inputs ───────────────────────────────────────────────────────────────────
// args.spec        : path or text of the ADR/spec
// args.provenance  : { repo, branch, commit, dirty, patch, patch_hash, captured_at }  (bound by the conductor)
// args.priorReviews: optional [reviewFilePath, ...] present only on a re-run after FIXES_REQUIRED
// args.humanAnswers: optional [{ question, answer }] — answers to synthesis escalations from a prior run.
//                    These feed ONLY synthesis (not derive/fan-out), so resume keeps those phases cached.
const spec = args && args.spec
const specPath = (args && args.spec_path) || null           // the real spec path, for source:"spec" fact refs
const prov = (args && args.provenance) || {}
const priorReviews = (args && args.priorReviews) || []
const humanAnswers = (args && args.humanAnswers) || []
const dirty = !!prov.dirty

// ── shared sub-schemas ───────────────────────────────────────────────────────
const KEBAB = '^[a-z0-9]+(?:-[a-z0-9]+)*$'                       // workstream ids
const TOKEN = '^[a-z0-9]+(?:-[a-z0-9]+)*\\.[a-z0-9]+(?:-[a-z0-9]+)*$'  // <namespace>.<fact-kebab>

// requires_existing_facts item — source-specific, fully TYPED ref. existing-code needs a
// content_hash on a dirty run so the provenance lens can check the cited lines against the snapshot.
const factItem = () => ({
  oneOf: [
    {
      type: 'object', additionalProperties: false, required: ['fact', 'source', 'ref'],
      properties: {
        fact: { type: 'string' }, source: { const: 'existing-code' },
        ref: {
          type: 'object', additionalProperties: false,
          required: dirty ? ['path', 'lines', 'content_hash'] : ['path', 'lines'],
          properties: { path: { type: 'string' }, lines: { type: 'string' }, symbol: { type: 'string' }, content_hash: { type: 'string', pattern: HASH } },
        },
      },
    },
    {
      type: 'object', additionalProperties: false, required: ['fact', 'source', 'ref'],
      properties: {
        fact: { type: 'string' }, source: { const: 'spec' },
        ref: { type: 'object', additionalProperties: false, required: ['path'], properties: { path: { type: 'string' }, section: { type: 'string' }, lines: { type: 'string' } } },
      },
    },
    {
      type: 'object', additionalProperties: false, required: ['fact', 'source', 'ref'],
      properties: {
        fact: { type: 'string' }, source: { const: 'human' },
        ref: { type: 'object', additionalProperties: false, required: ['answer_id', 'at'], properties: { answer_id: { type: 'string' }, at: { type: 'string' } } },
      },
    },
    {
      type: 'object', additionalProperties: false, required: ['fact', 'source', 'ref'],
      properties: {
        fact: { type: 'string' }, source: { const: 'external' },
        ref: { type: 'object', additionalProperties: false, required: ['url', 'version', 'retrieved'], properties: { url: { type: 'string' }, version: { type: 'string' }, retrieved: { type: 'string' } } },
      },
    },
  ],
})

// One GOAP Action Node. `strict` (used for synthesized nodes) additionally REQUIRES the
// precondition/assumption arrays so canonicalization + provenance audit trails are never dropped.
const goapNode = (strict) => {
  const required = ['id', 'workstream', 'title', 'action', 'effects', 'test_to_write_first', 'evidence', 'risk']
  if (strict) required.push('requires_effects', 'requires_existing_facts', 'open_assumptions')
  return {
    type: 'object', additionalProperties: false, required,
    properties: {
      id: { type: 'string' }, workstream: { type: 'string', pattern: KEBAB }, title: { type: 'string' },
      requires_effects: { type: 'array', uniqueItems: true, items: { type: 'string', pattern: TOKEN } },
      requires_existing_facts: { type: 'array', items: factItem() },
      open_assumptions: { type: 'array', items: { type: 'string' } },
      action: { type: 'string' },
      effects: { type: 'array', minItems: 1, uniqueItems: true, items: { type: 'string', pattern: TOKEN } },
      test_to_write_first: {
        type: 'object', additionalProperties: false, required: ['target', 'kind', 'description'],
        properties: { target: { type: 'string' }, kind: { enum: ['unit', 'integration', 'e2e'] }, description: { type: 'string' } },
      },
      evidence: {
        type: 'array', minItems: 1, items: {
          type: 'object', additionalProperties: false,
          required: dirty ? ['path', 'lines', 'content_hash'] : ['path', 'lines'],
          properties: { path: { type: 'string' }, symbol: { type: 'string' }, lines: { type: 'string' }, content_hash: { type: 'string', pattern: HASH }, note: { type: 'string' } },
        },
      },
      risk: { enum: ['low', 'med', 'high'] }, estimate: { type: 'string' },
    },
  }
}

// ── phase schemas ────────────────────────────────────────────────────────────
const HASH = '^sha256:[0-9a-f]{64}$'                             // content_hash format (see SKILL.md compute cmd)

const SPEC_QUALITY_SCHEMA = {
  type: 'object', additionalProperties: false, required: ['ok', 'score', 'gaps'],
  properties: {
    ok: { type: 'boolean' }, score: { type: 'number', minimum: 0, maximum: 1 },
    gaps: { type: 'array', items: { type: 'string' } }, rationale: { type: 'string' },
  },
}

const WORKSTREAMS_SCHEMA = {
  type: 'object', additionalProperties: false, required: ['route', 'reason', 'workstreams'],
  properties: {
    route: { enum: ['noop', 'lanes'] }, reason: { type: 'string' },
    workstreams: {
      type: 'array', items: {                                    // script owns the >8 clamp (see below)
        type: 'object', additionalProperties: false,
        required: ['id', 'title', 'rationale', 'seeds', 'scope'],
        properties: {
          id: { type: 'string', pattern: KEBAB }, title: { type: 'string' }, rationale: { type: 'string' },
          seeds: { type: 'array', minItems: 1, items: { type: 'string' } }, scope: { type: 'string' },
        },
      },
    },
    seed_vocabulary: { type: 'array', uniqueItems: true, items: { type: 'string', pattern: TOKEN } },
    dropped_or_merged_lanes: { type: 'array', items: { type: 'string' } },
  },
}

const GOAP_NODES_SCHEMA = {
  type: 'object', additionalProperties: false, required: ['nodes'],
  properties: { nodes: { type: 'array', minItems: 1, items: goapNode(false) } },  // a derived lane must yield ≥1 node
}

const SYNTHESIZED_PLAN_SCHEMA = {
  type: 'object', additionalProperties: false,
  required: ['nodes', 'ordered_plan', 'alias_map', 'node_merges', 'dropped_nodes', 'conflicts',
    'unresolved_facts', 'unresolved_dependencies', 'assumptions', 'escalations'],
  properties: {
    // FULL canonicalized nodes (strict) — the reviewable payload; ordered_plan only references them
    nodes: { type: 'array', minItems: 1, items: goapNode(true) },
    ordered_plan: {
      type: 'array', minItems: 1, items: {
        type: 'object', additionalProperties: false, required: ['id', 'depends_on'],
        properties: { id: { type: 'string' }, depends_on: { type: 'array', items: { type: 'string' } } },
      },
    },
    alias_map: {
      type: 'array', items: {
        type: 'object', additionalProperties: false, required: ['canonical', 'aliases'],
        properties: { canonical: { type: 'string' }, aliases: { type: 'array', items: { type: 'string' } } },
      },
    },
    conflicts: {
      type: 'array', items: {
        type: 'object', additionalProperties: true, required: ['kind', 'nodes', 'resolution'],
        properties: { kind: { type: 'string' }, nodes: { type: 'array', items: { type: 'string' } }, resolution: { type: 'string' } },
      },
    },
    // dedup record: which input node ids were merged INTO which surviving node — lets edge
    // preservation follow a consumer whose id changed during dedup.
    node_merges: {
      type: 'array', items: {
        type: 'object', additionalProperties: false, required: ['from', 'into'],
        properties: { from: { type: 'array', items: { type: 'string' } }, into: { type: 'string' } },
      },
    },
    // explicit ledger for a fan-out node Synthesis rejects outright (rather than merging) — so a node
    // can never just disappear from the plan without a recorded reason
    dropped_nodes: {
      type: 'array', items: {
        type: 'object', additionalProperties: false, required: ['id', 'reason'],
        properties: { id: { type: 'string' }, reason: { type: 'string' } },
      },
    },
    // structured so preservation can be checked by the SAME source::fact key node preservation uses
    unresolved_facts: {
      type: 'array', items: {
        type: 'object', additionalProperties: false, required: ['source', 'fact', 'reason'],
        properties: {
          source: { enum: ['existing-code', 'spec', 'human', 'external'] },
          fact: { type: 'string' }, reason: { type: 'string' },
        },
      },
    },
    // structured drop-ledger for dependency EDGES intentionally removed (by exact consumer_id + token)
    unresolved_dependencies: {
      type: 'array', items: {
        type: 'object', additionalProperties: false, required: ['consumer_id', 'token', 'reason'],
        properties: { consumer_id: { type: 'string' }, token: { type: 'string' }, reason: { type: 'string' } },
      },
    },
    assumptions: { type: 'array', items: { type: 'string' } },
    escalations: {
      type: 'array', items: {
        type: 'object', additionalProperties: false, required: ['kind', 'question'],
        // `nodes` links an escalation to the conflict node ids it resolves — matched by EXACT id, not substring
        properties: { kind: { type: 'string' }, question: { type: 'string' }, context: { type: 'string' }, nodes: { type: 'array', items: { type: 'string' } } },
      },
    },
  },
}

// Cross-reference invariants the schema alone cannot express (set equality, dangling/forward deps,
// dropped input facts). Returns a list of problems; empty ⇒ the plan is internally consistent.
function planProblems(plan, inputNodes) {
  const problems = []
  const nodes = (plan && plan.nodes) || []
  const op = (plan && plan.ordered_plan) || []
  const inputIds = new Set(inputNodes.map(n => n.id))
  if (!nodes.length) problems.push('synthesized nodes[] is empty after a non-empty fan-out')
  const ids = nodes.map(n => n.id)
  const idSet = new Set(ids)
  if (idSet.size !== ids.length) problems.push('duplicate ids in nodes[]')
  const opIds = op.map(o => o.id)
  const opSet = new Set(opIds)
  if (opIds.length !== opSet.size) problems.push('duplicate ids in ordered_plan')
  for (const id of opSet) if (!idSet.has(id)) problems.push(`ordered_plan references unknown node id: ${id}`)
  for (const id of idSet) if (!opSet.has(id)) problems.push(`node ${id} is missing from ordered_plan`)
  const pos = {}
  opIds.forEach((id, ix) => { pos[id] = ix })
  const depsById = {}
  op.forEach(o => { depsById[o.id] = o.depends_on || [] })
  op.forEach((o, ix) => (o.depends_on || []).forEach(d => {
    if (!idSet.has(d)) problems.push(`${o.id}.depends_on points at unknown id ${d}`)
    else if (pos[d] === undefined || pos[d] >= ix) problems.push(`${o.id} must be ordered AFTER its dependency ${d}`)
  }))

  // Canonicalization + structured ledgers, shared by every edge check below. All matching is EXACT
  // (canonical token / node id), never a JSON substring search.
  const aliasCanon = {}
  ;(plan.alias_map || []).forEach(m => (m.aliases || []).forEach(a => { aliasCanon[a] = m.canonical }))
  const canon = t => aliasCanon[t] || t
  // exact per-CONSUMER edge set (consumer_id::token) — a token-only set would let one consumer's ledger
  // entry wrongly excuse another consumer requiring the same missing token.
  const unresolvedDepEdges = new Set((plan.unresolved_dependencies || []).map(d => `${d.consumer_id}::${canon(d.token)}`))
  const escalationRefsNode = id => (plan.escalations || []).some(e => (e.nodes || []).includes(id))
  const conflictNodeSets = (plan.conflicts || []).map(c => new Set(c.nodes || []))

  // Semantic edge correctness — the central promise. Only meaningful once the plan is structurally
  // sound (ids line up), so gate on no structural problems to avoid cascading noise.
  if (problems.length === 0) {
    const producers = {}                                     // canonical effect token -> [producer node ids]
    nodes.forEach(n => (n.effects || []).forEach(e => { const c = canon(e); (producers[c] = producers[c] || []).push(n.id) }))
    nodes.forEach(n => (n.requires_effects || []).forEach(raw => {
      const tok = canon(raw)
      const prod = (producers[tok] || []).filter(pid => pid !== n.id)  // a node's own effect can't satisfy its own precondition
      if (prod.length === 0) {                               // no producer ⇒ THIS consumer's edge must be ledgered or escalated
        if (!unresolvedDepEdges.has(`${n.id}::${tok}`) && !escalationRefsNode(n.id)) problems.push(`requires_effects token '${tok}' (needed by ${n.id}) has no producer and no unresolved_dependencies/escalation entry for ${n.id}`)
        return
      }
      if (prod.length > 1) {                                 // ambiguous ⇒ require a conflict naming ≥2 of the producers
        const covered = conflictNodeSets.some(s => prod.filter(p => s.has(p)).length >= 2)
        if (!covered) problems.push(`effect token '${tok}' has multiple producers (${prod.join(', ')}) with no conflict recording the collision`)
      }
      prod.forEach(pid => {                                  // producer must precede the consumer AND be a direct depends_on edge
        if (pos[pid] === undefined || pos[pid] >= pos[n.id]) problems.push(`producer ${pid} of '${tok}' must be ordered before consumer ${n.id}`)
        if (!(depsById[n.id] || []).includes(pid)) problems.push(`${n.id}.depends_on must include producer ${pid} of required token '${tok}'`)
      })
    }))
  }

  // Dependency-EDGE preservation (edges, not vocabulary): each input edge (consumer, canonical token)
  // must survive on its node — or on the node it was merged into (node_merges) — OR be recorded in the
  // structured `unresolved_dependencies` ledger by EXACT (consumer_id, token). A producer-side `effects`
  // entry does NOT count; a set-level "token appears somewhere" does NOT count.
  // Validate node_merges before trusting it to redirect preservation: `into` must be a surviving node,
  // and a merged-away `from` must be ABSENT from the output (a real merge removes the source). An
  // invalid mapping is flagged and does NOT redirect — so a bogus merge cannot excuse a dropped edge.
  const mergeTarget = {}
  const seenFrom = new Set()
  ;(plan.node_merges || []).forEach(m => {
    if (!idSet.has(m.into)) { problems.push(`node_merges.into '${m.into}' is not a surviving node`); return }
    if (!(m.from || []).length) problems.push(`node_merges entry into '${m.into}' has an empty from[]`)
    ;(m.from || []).forEach(f => {
      if (f === m.into) { problems.push(`node_merges.from '${f}' equals into '${m.into}' — a node cannot merge into itself`); return }
      if (!inputIds.has(f)) { problems.push(`node_merges.from '${f}' is not a fan-out input node`); return }
      if (seenFrom.has(f)) { problems.push(`node_merges maps '${f}' more than once (conflicting merge sources)`); return }
      seenFrom.add(f)
      if (idSet.has(f)) { problems.push(`node_merges maps '${f}' -> '${m.into}' but '${f}' still exists in nodes — not a real merge`); return }
      mergeTarget[f] = m.into
    })
  })
  const target = id => mergeTarget[id] || id
  const nodeById = {}
  nodes.forEach(n => { nodeById[n.id] = n })
  inputNodes.forEach(n => (n.requires_effects || []).forEach(rawTok => {
    const tok = canon(rawTok)
    const tgt = target(n.id)                                  // only redirects through a VALIDATED merge
    const outNode = nodeById[tgt]
    const onNode = outNode && (outNode.requires_effects || []).map(canon).includes(tok)
    const ledgered = unresolvedDepEdges.has(`${n.id}::${tok}`) // ledger ALWAYS by the original consumer id
    if (!onNode && !ledgered) problems.push(`input dependency edge (${n.id} requires '${tok}') was dropped: not preserved on its node/merge-target ${tgt}, and not ledgered by ${n.id} in unresolved_dependencies`)
  }))

  // NODE + EFFECT preservation: an entire fan-out node (and the effect it contributes) must not vanish.
  // Each input node must survive in `nodes`, map through a validated merge, or be listed in
  // `dropped_nodes` with a reason — and these are MUTUALLY EXCLUSIVE (a drop can't also survive/merge,
  // else it becomes an exemption that hides lost effects). A SURVIVING node's effects are always
  // checked, regardless of any drop entry.
  const droppedNodeIds = new Set((plan.dropped_nodes || []).map(d => d.id))
  ;(plan.dropped_nodes || []).forEach(d => {
    if (!inputIds.has(d.id)) problems.push(`dropped_nodes id '${d.id}' is not a fan-out node`)
    if (!String(d.reason || '').trim()) problems.push(`dropped_nodes '${d.id}' has an empty reason`)
    if (idSet.has(d.id)) problems.push(`dropped_nodes '${d.id}' also survives in nodes — inconsistent ledger`)
    if (mergeTarget[d.id]) problems.push(`dropped_nodes '${d.id}' is also a validated merge source — inconsistent ledger`)
  })
  inputNodes.forEach(n => {
    const tgt = target(n.id)
    if (!idSet.has(tgt)) {                                      // node does not survive (itself or via a valid merge)
      if (!droppedNodeIds.has(n.id)) problems.push(`input node '${n.id}' vanished: not in nodes, not a validated merge target, not in dropped_nodes`)
      return                                                   // legitimately rejected ⇒ effects go with it (consumers caught elsewhere)
    }
    const outEffs = new Set((nodeById[tgt].effects || []).map(canon))  // surviving ⇒ effects MUST be preserved (no drop exemption)
    ;(n.effects || []).forEach(e => {
      if (!outEffs.has(canon(e))) problems.push(`effect '${canon(e)}' from input node ${n.id} was dropped: not present on surviving node/merge-target ${tgt}`)
    })
  })

  // Every conflict resolved as ESCALATE must have a matching escalations entry whose `nodes` shares an
  // EXACT id with the conflict — otherwise a human-blocking conflict slips past needs_human into the panel.
  ;(plan.conflicts || []).filter(c => String(c.resolution || '').trim().toUpperCase().startsWith('ESCALATE')).forEach(c => {
    const cnodes = c.nodes || []
    const matched = cnodes.length
      ? (plan.escalations || []).some(e => (e.nodes || []).some(id => cnodes.includes(id)))  // exact id intersection
      : (plan.escalations || []).length > 0                                                  // no nodes named ⇒ any escalation
    if (!matched) problems.push(`conflict on [${cnodes.join(', ')}] is ESCALATE but no escalations entry references its nodes`)
  })

  // Preservation by IDENTITY (source::fact), not count: every input fact must survive into the plan
  // or appear in the structured `unresolved_facts` ledger; every input assumption likewise.
  const factKey = f => `${f.source || ''}::${f.fact || ''}`
  const factKeys = ns => new Set(ns.flatMap(n => (n.requires_existing_facts || []).map(factKey)))
  const outFactKeys = factKeys(nodes)
  const unresolvedKeys = new Set((plan.unresolved_facts || []).map(factKey))   // structured {source,fact,reason}
  for (const k of factKeys(inputNodes)) {
    if (!outFactKeys.has(k) && !unresolvedKeys.has(k)) problems.push(`existing fact dropped with no ledger entry: ${k}`)
  }
  const outAssume = new Set([...nodes.flatMap(n => n.open_assumptions || []), ...((plan.assumptions) || [])])
  for (const a of new Set(inputNodes.flatMap(n => n.open_assumptions || []))) {   // exact membership, not substring
    if (!outAssume.has(a)) problems.push(`open assumption dropped: '${a}' is not in any node's open_assumptions or top-level assumptions`)
  }
  return problems
}

// ── prompt builders ──────────────────────────────────────────────────────────
const provLine = `Repo ${prov.repo || '(cwd)'} @ commit ${prov.commit || '(unknown)'}` +
  (dirty ? ` + dirty patch ${prov.patch || '(unsaved)'}` : '') +
  (specPath ? ` Spec file: ${specPath} (use this exact path for any source:"spec" fact ref).` : '') +
  `. Every code claim must cite real source at this revision.`
// Conductor SHOULD pass spec text (it reads any file first). Defensive: if a bare path slips through,
// the agent reads it rather than scoring the path string.
const specNote = `If the CHANGE REQUEST below is a bare filesystem path rather than prose, READ that
file first and use its CONTENTS as the change request — never evaluate the path string itself.`

// rubric:gate:begin — GENERATED from references/spec-quality.md; do NOT hand-edit (run dev/orchestrate/tests/rubric-drift.sh)
const RUBRIC_GATE = `
- Goal clear: the goal or problem being solved is stated unambiguously
- Acceptance criteria present: at least one verifiable acceptance criterion is stated
- Scope bounded: what is included is explicit and finite
- Constraints stated: hard constraints and non-negotiables are listed
- Out-of-scope stated: what is explicitly not included is listed
`.trim()
// rubric:gate:end

const gatePrompt = (s) => `You are a spec-quality gate for a code-planning workflow.
${specNote}

Assess this change request against the rubric — every dimension must hold:
${RUBRIC_GATE}
Return ok=false with concrete \`gaps\` (what a human must clarify) if any dimension fails — a garbage
spec yields a confidently structured garbage plan, so fail loudly rather than proceed.

CHANGE REQUEST:
${s}`

const derivePrompt = (s) => `You are the "Understand" step of a code-grounded planning workflow.
${provLine}
${specNote}

Read the change request, then SURVEY THE REAL CODEBASE (use CodeGraph if a .codegraph/ dir exists,
else Grep/Glob/Read) and DERIVE the workstreams this specific change needs — do NOT assume a fixed
API/Data/UI/Auth/Infra carve-up. Skip lanes that do not apply.

Routing:
- If no code change is warranted (docs-only / no-op), return route:"noop" with the reason.
- Otherwise route:"lanes" with 1..8 workstreams (fewer is better; if you'd exceed 8, MERGE related
  concerns and list what you merged in \`dropped_or_merged_lanes\`). A pure data-model migration is
  ONE lane (["data"]), not five. Each lane MUST name concrete \`seeds\` (files/symbols you actually
  found) or it is ungrounded — do not invent lanes to pad the count. Each lane \`id\` is kebab-case
  and is the namespace for that lane's effect tokens (id "api" → tokens "api.<fact-kebab>").
- Populate \`seed_vocabulary\` with the effect tokens you already expect (e.g. "data.share-table-exists")
  so the fan-out agents converge on shared token names.

CHANGE REQUEST:
${s}`

const analyzePrompt = (lane, s, vocab) => `You are a code-grounded analysis agent for the
"${lane.title}" (${lane.id}) workstream of a larger change. ${provLine}
${specNote}

Seeds to start from: ${(lane.seeds || []).join(', ')}
Scope: ${lane.scope}
Shared effect-token vocabulary so far (reuse these exact tokens where they fit): ${(vocab || []).join(', ') || '(none yet)'}

ANALYZE THE REAL CODE at/around your seeds and produce the GOAP Action Nodes to implement your slice.
Rules (the schema enforces shape — get the substance right):
- Every node needs \`evidence\` (path + line range \`Lx-Ly\`, symbol where apt) citing source you read.
  ${dirty ? 'The worktree is DIRTY: a content_hash of each cited range is REQUIRED on every evidence item AND on every existing-code fact ref.' : ''}
- Classify each precondition by source: \`requires_effects\` = a dependency on ANOTHER node's effect
  (an effect TOKEN "<ns>.<fact-kebab>"); \`requires_existing_facts\` = already true in repo/spec/env/human
  policy — each needs a source-specific \`ref\`: existing-code→{path,lines,(symbol)${dirty ? ',content_hash' : ''}},
  spec→{path,(section)}, human→{answer_id,at}, external→{url,version,retrieved}; \`open_assumptions\` =
  unresolved questions. Never model an already-true fact as a requires_effects token.
- \`effects\` = normalized tokens "${lane.id}.<fact-kebab>" this node makes true.
- Write the FAILING TEST FIRST: \`test_to_write_first\` with a concrete target, kind, description.
- Set \`risk\` honestly (feeds provenance auditing + the exit gate).

CHANGE REQUEST (for context):
${s}`

const synthesizePrompt = (nodes, reviews, answers, problems) => `You are the "Synthesize" barrier.
You are given ALL GOAP nodes from every workstream. Produce a single dependency-ordered TDD plan by
following the synthesis contract EXACTLY, and RETURN THE FULL CANONICALIZED NODES in \`nodes\` — every
field including requires_effects, requires_existing_facts, open_assumptions (do not drop them; they
carry the audit trail). \`ordered_plan\` is ONLY the id+depends_on ordering; its id set MUST equal the
\`nodes\` id set, ids MUST be unique, and every depends_on MUST reference a node that comes EARLIER.
1. Canonicalize effect/precondition tokens: merge aliases to one canonical token, record every merge
   in \`alias_map\` ({canonical, aliases}). If a token is ambiguous/overly broad and you CANNOT safely
   merge it, do NOT guess — add an \`escalations\` entry asking the human to disambiguate.
2. Dedup identical/overlapping actions across lanes into one node (union evidence + effects). Record
   EVERY merge in \`node_merges\` as {from:[original ids], into: surviving id} — this is how the
   verifier follows a dependency whose consumer node id changed. A merge REMOVES the \`from\` ids: they
   must NOT appear in \`nodes\` or \`ordered_plan\` (only \`into\` survives), and \`into\` must be a real
   node. Never list a node both in \`nodes\` and as a merge \`from\`. PRESERVE consumer node ids where
   you can. EVERY input node must end up either in \`nodes\`, or merged (node_merges), or explicitly in
   \`dropped_nodes\` as {id, reason} — a node may never just vanish. When you merge, UNION the merged
   nodes' \`effects\` onto \`into\` (a merged node's effect must survive on its target).
3. Reconcile conflicts EXPLICITLY (migration-ordering, ownership, contradictory-assumption, tradeoff)
   — each a \`conflicts\` entry {kind, nodes, resolution}. If a conflict needs a human decision, set
   resolution:"ESCALATE: ..." AND add an \`escalations\` entry whose \`nodes\` array repeats the
   conflict's node ids (they are matched by EXACT id).
4. Topo-sort by \`requires_effects\` ↔ \`effects\` (canonicalized) ONLY into \`ordered_plan\`. Every
   \`requires_effects\` token MUST be produced by exactly one other node whose id is in the consumer's
   \`depends_on\` and ordered EARLIER. A token with NO producer goes in \`unresolved_dependencies\` as
   {consumer_id, token, reason} (or an escalation naming the consumer). Do NOT silently drop a
   dependency edge from the input: if you remove an input node's \`requires_effects\` edge, either keep
   it on the node (or its merge target) or record it in \`unresolved_dependencies\` by the same
   consumer_id + token. requires_existing_facts are NOT edges — any input fact you do not carry forward
   MUST appear in \`unresolved_facts\` as {source, fact, reason} (same source+fact). Every input
   \`open_assumptions\` MUST appear in some node's open_assumptions or in top-level \`assumptions\`.
   Report any cycle as conflict{kind:"cycle",...} with a proposed break.
Leave \`escalations\` empty ONLY if nothing needs a human decision.${answers && answers.length
      ? `\n\nHUMAN DECISIONS — apply these as SETTLED and resolve the matching escalations WITH them; do
NOT re-raise the same escalation: ${JSON.stringify(answers)}`
      : ''}${reviews && reviews.length
      ? `\n\nRE-RUN after a Codex critique. Read the prior review files and address their findings while
re-emitting (do not merely restate them — fix the plan): ${reviews.join(', ')}.`
      : ''}${problems && problems.length
      ? `\n\nYour PREVIOUS synthesis output was structurally INVALID. Fix exactly these and re-emit a
complete, consistent plan: ${JSON.stringify(problems)}`
      : ''}

GOAP NODES (JSON):
${JSON.stringify(nodes)}`

// ── orchestration ────────────────────────────────────────────────────────────
phase('Understand')
const gate = await agent(gatePrompt(spec), { label: 'spec-quality', schema: SPEC_QUALITY_SCHEMA })
if (!gate || !gate.ok) return { blocked: true, gaps: (gate && gate.gaps) || ['spec-quality gate failed'] }

const ws = await agent(derivePrompt(spec), { label: 'derive-workstreams', schema: WORKSTREAMS_SCHEMA })
if (!ws) return { blocked: true, gaps: ['derive-workstreams failed to return a valid result'] }  // a failure is NOT a no-op
if (ws.route === 'noop') return { noop: true, reason: ws.reason || 'no code change warranted' }    // only an explicit route:noop

let lanes = ws.workstreams || []
let dropped = ws.dropped_or_merged_lanes || []
if (lanes.length === 0) {                                   // route:lanes but nothing grounded ⇒ failure, not a no-op
  return { blocked: true, gaps: ['derive-workstreams returned route=lanes with no grounded workstreams'] }
}
if (lanes.length > 8) {                                     // script owns the clamp; record what it drops
  const cut = lanes.slice(8).map(l => l.id)
  dropped = dropped.concat(cut)
  log(`derived ${lanes.length} workstreams; clamping to 8, dropping: ${cut.join(', ')}`)
  lanes = lanes.slice(0, 8)
}
const laneIds = lanes.map(l => l.id)                        // ids are the token namespace + fan-out label — must be unique
if (new Set(laneIds).size !== laneIds.length) {
  const dupes = [...new Set(laneIds.filter((id, i) => laneIds.indexOf(id) !== i))]
  return { blocked: true, gaps: [`derive produced duplicate workstream ids (namespace/label collision): ${dupes.join(', ')}`] }
}
log(`workstreams (${lanes.length}): ${laneIds.join(', ')}`)

phase('Fan-out')
const vocab = ws.seed_vocabulary || []
const nodeSets = await parallel(lanes.map(lane => () =>
  agent(analyzePrompt(lane, spec, vocab), { label: `analyze:${lane.id}`, phase: 'Fan-out', schema: GOAP_NODES_SCHEMA })))
// index-preserving check: a lane whose agent died (null) or returned no nodes must NOT silently vanish
// from synthesis — that would drop a whole workstream with no ledger/review visibility.
const emptyLanes = lanes.filter((lane, ix) => !nodeSets[ix] || !Array.isArray(nodeSets[ix].nodes) || nodeSets[ix].nodes.length === 0)
if (emptyLanes.length) return { blocked: true, gaps: [`fan-out returned no GOAP nodes for workstream(s): ${emptyLanes.map(l => l.id).join(', ')}`] }
const nodes = nodeSets.flatMap(r => r.nodes)   // barrier: ALL nodes from EVERY workstream
log(`collected ${nodes.length} GOAP nodes across ${lanes.length} workstreams`)

phase('Synthesize')
let plan = await agent(synthesizePrompt(nodes, priorReviews, humanAnswers),
  { label: 'synthesize', schema: SYNTHESIZED_PLAN_SCHEMA })
let problems = planProblems(plan, nodes)
if (problems.length) {                                      // one bounded corrective pass on a self-inconsistent plan
  log(`synthesis was self-inconsistent (${problems.length} problem(s)); running one corrective pass`)
  plan = await agent(synthesizePrompt(nodes, priorReviews, humanAnswers, problems),
    { label: 'synthesize-fix', schema: SYNTHESIZED_PLAN_SCHEMA })
  problems = planProblems(plan, nodes)
}
if (problems.length) return { blocked: true, gaps: problems.map(p => `synthesis: ${p}`) }

const escalations = (plan && plan.escalations) || []
const base = { plan, workstreams: lanes, dropped_lanes: dropped, node_count: nodes.length,
  provenance: Object.assign({}, prov, specPath ? { spec_path: specPath } : {}) }
if (escalations.length) {                                  // stop BEFORE the Codex panel; conductor asks the human
  log(`synthesis raised ${escalations.length} human-decision escalation(s); returning needs_human`)
  return Object.assign({ needs_human: escalations }, base)
}
return base
