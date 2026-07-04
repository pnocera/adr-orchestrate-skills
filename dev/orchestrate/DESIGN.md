# Design — `orchestrate` skill

A Claude Code skill that implements the ORCHESTRATION workflow from `orchestration.jpeg`,
with the fixes called out in [`ANALYSIS.md`](./ANALYSIS.md) baked in from the start.

> **One line:** turn a well-specified change request (ADR / spec / issue) into a
> **dependency-ordered, test-first, code-grounded GOAP execution plan** — via a
> *dynamically-derived* fan-out of code-grounded analysis agents, a synthesis barrier that
> reconciles conflicts, and a **perspective-diverse Codex critique panel** that loops back
> until the plan is clean. The human ratifies and authors the plan of record.

> **Revision r3** — incorporates two Codex review rounds
> (`reviews/2026-07-04-orchestrate-skill-design-codex-review.md` → FIXES_REQUIRED, then `-r2.md` →
> **GO**). Changes are flagged inline as `[fix Bn/WARNn/NITn]` (r1) and `[fix r2/WARNn/NITn]` (r2).

---

## 1. Design principles (each maps to an `ANALYSIS.md` finding)

| Principle | Fixes (ANALYSIS §) |
|---|---|
| **Fan-out is derived, not fixed.** "Understand" reads the spec + surveys real code and *emits the workstream list* (`0..8` lanes); irrelevant lanes are never spawned. | "The five workstreams may be fixed" |
| **Every node carries provenance.** GOAP nodes include evidence pointers (path, symbol, line range, commit + diff hash) and a concrete test target. Provenance auditing is *mandatory and tiered*, never fully skipped. | "No evidence/provenance model — the omission I'd rank highest" |
| **Synthesis reconciles, it doesn't just concatenate.** Explicit token canonicalization, dedup, conflict resolution (migration order, ownership, security-vs-UX, contradictory assumptions), and an unresolved-assumptions log. | "No cross-agent conflict handling" |
| **Critique is a perspective-diverse panel, not one critic.** N independent Codex reviewers, each a distinct lens, run concurrently. | "One critique agent is a single point of failure" + Meta observation |
| **Loop has an explicit exit.** Loop until every lens is `GO`, or a human explicitly accepts residual findings; hard cap + human escalation on survival; persistent unresolved-issue log. | "No termination condition on the loop" |
| **The intake gate is explicit.** A spec-quality check runs *before* fan-out; an under-specified spec is surfaced to the human, not silently structured into garbage. | "'Survived veto + re-review' is doing a lot of quiet work" |
| **Human owns the plan of record.** The workflow synthesizes nodes and produces a ratifiable draft + full audit trail; the human writes/owns the final doc. | "Human-in-the-loop is honest about its role" (kept) |

**Why Codex for the critique panel (your suggestion, and the right one).** The whole value of
an adversary is the perspective the author cannot have. A Claude critic of a Claude-synthesized
plan shares failure modes. Codex is a *different model* driven through the existing `codex-review`
skill — genuine independence, and the skill already enforces the "minimal instructions → discover
the unknown unknowns" discipline. We run several Codex reviews concurrently, one per lens.

---

## 2. Architecture — six phases

```
              ┌─────────────────────────────────────────────────────────────────────┐
 CONDUCTOR ►  │  0. GATE      provenance binding + spec-quality check + human ask     │
 (top-level)  └───────────────────────────────┬─────────────────────────────────────┘
                                               ▼
   WORKFLOW ► ┌─────────────────────────────────────────────────────────────────────┐
              │  1. UNDERSTAND  derive workstreams from spec + real code (0..8 lanes)  │
              └───────────────────────────────┬─────────────────────────────────────┘
                                               ▼
 2. FAN-OUT ► ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐   one Claude subagent / workstream
              │  ws A  │ │  ws B  │ │  ws C  │ │  ...   │  each returns GOAP node(s) + evidence
              └───┬───┘ └───┬───┘ └───┬───┘ └───┬───┘
                  └─────────┴────┬────┴─────────┘
                                 ▼   (barrier)
              ┌─────────────────────────────────────────────────────────────────────┐
              │  3. SYNTHESIZE  canonicalize tokens → dedup → reconcile → topo-sort   │◄──┐
              │                 → open-assumptions log                                │   │
              └───────────────────────────────┬─────────────────────────────────────┘   │
                                               ▼                                          │
 4. PANEL   ► ┌───────────┐ ┌───────────┐ ┌───────────┐ ┌──────────┐  Codex reviews      │ FIXES_REQUIRED
 (conductor)  │correctness│ │integration│ │test-cover.│ │provenance│  concurrent, one    │ (feed prior
              └─────┬─────┘ └─────┬─────┘ └─────┬─────┘ └────┬─────┘  per lens → VERDICT  │  review files
                    └─────────────┴──────┬──────┴────────────┘                            │  back in)
                                         ▼                                                │
                          all GO?  or human accepts residual? ─── no ────────────────────┘
                                         │ yes (or cap → escalate to human)
                                         ▼
              ┌─────────────────────────────────────────────────────────────────────┐
              │  5. DELIVER   ratifiable TDD plan + assumption log + critique trail   │
              │               → HUMAN writes/owns the plan of record                  │
              └─────────────────────────────────────────────────────────────────────┘
```

The **conductor** (top-level Claude, driven by SKILL.md) owns Phase 0, the Phase 4 Codex panel, the
loop, and Phase 5 — because only the conductor can call `AskUserQuestion` and shell out to the Codex
TUI. The **workflow** owns Phases 1–3 (the deterministic, structured-output core). `[fix WARN2]`

---

## 3. The contract: GOAP Action Node schema

The single most important artifact. Every fan-out agent emits an array of these. It is a JSON
Schema so the fan-out is structured output (validated, retried on mismatch). Provenance and a
concrete test target are **required**, not optional — that is the ANALYSIS fix.

`[fix B4]` **Preconditions are split by source.** A precondition that is a *dependency on another
node's effect* is a graph edge (feeds the topo-sort). A precondition that is *already true in the
repo / spec / environment / human policy* is a state assertion (must be recorded and evidenced, but
is **not** a graph edge — otherwise the topo-sort reports valid plans as "missing dependencies" or
tempts agents to fabricate nodes just to satisfy a token).

```jsonc
{
  "id": "api.create-share-endpoint",          // stable, machine-readable, unique
  "workstream": "api",
  "title": "Add POST /shares endpoint",

  "requires_effects": ["data.share-table-exists"],   // GRAPH EDGES — match other nodes' effects
  "requires_existing_facts": [                      // already-true; NOT edges; must be evidenced
    { "fact": "auth.actor-can-share", "source": "existing-code",
      "ref": { "path": "src/auth/policy.rs", "symbol": "can_share", "lines": "L88-97" } }
  ],
  "open_assumptions": ["share visibility defaults to private"],  // unresolved → surfaced, not hidden

  "action": "Add handler + route + request/response DTOs for creating a share.",
  "effects": ["api.share-endpoint-exists"],         // normalized tokens this node makes true

  "test_to_write_first": {
    "target": "tests/api/shares_test.rs::create_share_returns_201",
    "kind": "integration",                          // unit | integration | e2e
    "description": "POST /shares with valid body returns 201 + id; 403 without perm."
  },
  "evidence": [                                      // REQUIRED (minItems:1) — how the agent knows
    { "path": "src/api/router.rs", "symbol": "Router::mount", "lines": "L44-71",
      "note": "existing mount pattern to follow" }
  ],
  "risk": "med",                                     // low | med | high  → provenance tiering + optional low-risk exit
  "estimate": "S"                                    // T-shirt, optional
}
```

- `source` on an existing-fact is one of `existing-code | spec | human | external`. **Every**
  existing-fact needs a lightweight provenance `ref` so it stays auditable `[fix r2/WARN5]`:
  `existing-code` → the full `evidence` object (path/symbol/lines); `spec` → spec path + section/line;
  `human` → the answer-record id + timestamp (from the Phase 0 / acceptance log); `external` →
  URL/doc + version + retrieval date. Synthesis topo-sorts **only** `requires_effects` and surfaces
  unresolved `requires_existing_facts` / `open_assumptions` separately. `[fix B4]`
- **Normalized precondition/effect vocabulary.** `requires_effects`/`effects` tokens are drawn from a
  shared namespace `"<workstream>.<fact-kebab>"`. The Understand phase seeds an initial vocabulary;
  Synthesis runs a **mandatory canonicalization pass** (see §4.3) to merge aliases before sorting —
  seeding alone does not prevent independently-generated aliases. `[fix WARN4]`
- Provenance binding is a run-level record injected into every evidence pointer's context (§4.0),
  not repeated per node.

`references/goap-schema.md` ships the full JSON Schema + the token-naming rule.

---

## 4. Phase-by-phase

### Phase 0 — Gate (conductor-owned: provenance binding + spec quality)  `[fix WARN2]`
- **Bind provenance once, richly.** Resolve and record
  `{ repo, branch, commit, dirty, patch, patch_hash, captured_at }`. `[fix WARN1]`
  - `captured_at` is supplied by the conductor (the workflow engine cannot call `Date.now()`).
  - If the worktree is **dirty**, a hash alone is not a snapshot — it detects drift but cannot
    reconstruct the cited content. So **persist the actual dirty patch** (`git diff --binary` stored
    as `patch`, with `patch_hash` its digest), and give every evidence citation a **per-citation
    content/snippet hash** of the exact lines it points at. `[fix r2/WARN1]` The provenance lens
    becomes **mandatory** for the run and, before auditing, **recomputes the current worktree state
    and compares it to `patch_hash` + each citation's content hash**; on mismatch it aborts the round
    and the conductor asks the human to re-snapshot (or, offered up front via `AskUserQuestion`, to
    stash/commit first for a clean committed anchor).
- **Spec-quality check.** One agent scores the spec against a rubric (goal clear? acceptance
  criteria? scope bounded? constraints + out-of-scope stated?). If below threshold, the conductor
  **stops and surfaces the gaps to the human via `AskUserQuestion`** before any fan-out. (The
  workflow *cannot* prompt the human; if the quality check runs inside the workflow it can only
  return `{ blocked, gaps }` for the conductor to act on — see §6 for the exact ownership split.)
  `[fix WARN2]`

### Phase 1 — Understand → derive workstreams (DYNAMIC, `0..8` lanes)  `[fix B1]`
- One orchestrator agent reads the spec and **surveys real code** (CodeGraph if `.codegraph/`
  exists, else Grep/Glob/Read) and emits the fan-out as an **object** (`WORKSTREAMS_SCHEMA`) — not a
  bare array — so the no-op route can carry its reason `[fix r2/WARN3]`:
  ```jsonc
  { "route": "lanes",                         // "noop" | "lanes"
    "reason": "adds a share feature across api + data",
    "workstreams": [
      { "id": "api", "title": "API & Services", "rationale": "adds 2 endpoints",
        "seeds": ["src/api/router.rs", "ShareService"], "scope": "..." } ],
    "dropped_or_merged_lanes": [] }            // populated when >8 lanes are clamped
  ```
- **Count routing is explicit — no minimum-of-2 clamp:** `[fix B1]`
  - `0` → **stop**: no code change is warranted; the conductor reports why (e.g. spec is a no-op or
    docs-only) instead of inventing lanes.
  - `1` → a single analysis lane (e.g. a pure data-model migration yields exactly `["data"]`).
  - `2..8` → fan out. `>8` is clamped to 8 with the dropped/merged lanes logged.
- Each lane must name concrete `seeds` (files/symbols) or it is rejected as ungrounded.
- Emits the seed effect/precondition vocabulary for the schema.

### Phase 2 — Fan-out (code-grounded analysis)
- One Claude subagent per workstream, `schema: GOAP_NODES`. Prompt: analyze the **real code** at
  your seeds; produce the GOAP nodes to implement your slice; **cite evidence for every claim**;
  classify each precondition as `requires_effects` (a dependency), `requires_existing_facts` (already
  true — evidence it), or `open_assumptions`; write the test-first target; declare effects in the
  shared vocabulary; set risk. Runs concurrently.
- A node with an empty `evidence` array, or an `existing-code` fact without evidence, is rejected at
  validation (`minItems: 1`) → the agent retries.

### Phase 3 — Synthesize (barrier: canonicalize → reconcile → order)
The one place all nodes are needed together. A synthesis agent:
1. **Canonicalize tokens** `[fix WARN4]` — merge alias effect/precondition tokens
   (`api.endpoint-exists` ≡ `api.share-endpoint-added`), reject ambiguous/overly-broad tokens,
   preserve an **alias map in the audit trail**, and request a retry / human clarification when two
   tokens cannot be safely merged.
2. **Dedup** identical/overlapping actions across workstreams.
3. **Reconcile conflicts** explicitly — migration ordering, ownership collisions, contradictory
   assumptions, security-vs-UX tradeoffs. Each reconciliation is logged with its resolution.
4. **Topo-sort by `requires_effects` ↔ `effects` only** `[fix B4]` into a dependency-ordered plan;
   detect cycles and report them as conflicts (not silent). Unresolved `requires_existing_facts`
   (no matching evidence) and `open_assumptions` are collected into the assumptions log, **not**
   treated as missing dependencies.
5. Emit the **open-assumptions / open-questions log**.
Output schema `SYNTHESIZED_PLAN`:
`{ ordered_plan, alias_map, conflicts, unresolved_facts, assumptions }`.

### Phase 4 — Critique panel (Codex, perspective-diverse) — conductor-driven
- For each **lens**, write a *minimal* review-instructions file (per the codex-review discipline —
  say what the artifact is, point at the synthesized plan + evidence, let Codex discover gaps) and
  launch `codex_session.sh review` **in the background**, concurrently:
  - **correctness** — missing deps, uncovered risks, edge cases, wrong action semantics.
  - **integration** — cross-workstream gaps, contract mismatches at the seams, ordering hazards.
  - **test-coverage** — test completeness **+ false-green holes** (a test that passes even if the
    behaviour regresses). This lens **owns** the false-green audit request — it must be written into
    the lens's instructions file, because `codex_session.sh` does not inject it. `[fix NIT1]`
  - **provenance** — audit each node's `evidence`/existing-facts against cited source: does
    `src/api/router.rs:L44` actually contain `Router::mount`? Kills confident-but-wrong claims.
    **Mandatory & tiered** `[fix WARN6]`: always audits every `risk: high` node and every citation
    on a **dirty-worktree** run; audits a bounded sample of low/med nodes; every skipped citation is
    recorded with its reason (never silently dropped).
- **In the primary mode, a lens emits only prose + the closing `VERDICT: GO` | `VERDICT:
  FIXES_REQUIRED` line** — nothing more is required, preserving the codex-review minimal-instructions
  discipline. The extra machine-readable findings block is required **only when the opt-in low-risk
  auto-exit is enabled** (§5); the two contracts are mutually exclusive, not both-on. `[fix r2/WARN2, B2]`

`[fix B3]` **Completion signal — a required upstream fix.** The design's loop depends on the
authoritative `DONE`/`Worked for` pane signal, but the current `codex_session.sh review` marks
success as soon as the review file is **non-empty** and then **closes the window** — exactly the
partial-file race the codex-review skill warns about, and it destroys the pane evidence. This skill
therefore has a hard dependency: **either** (a) patch `codex_session.sh review` to wait for
`^DONE`/`Worked for` in the pane before reading/closing (preferred), **or** (b) the conductor drives
the fallback precisely `[fix r2/WARN4]`: launch each lens with a **deterministic session name**
`--session orchestrate-<run>-<lens>-r<round> --keep-open`, then recover `{session, sock, pane}` from
`codex_session.sh list` (or have the helper print them), and **poll
`WEZTERM_UNIX_SOCKET=<sock> wezterm cli get-text --pane-id <pane>` for `^DONE`/`Worked for` before
reading the review file** — never treating the helper's process exit as completion. Either way this
is a prerequisite, not assumed already satisfied.

### Phase 5 — Deliver
- Assemble the **ratifiable package**: dependency-ordered TDD plan, alias map, conflict resolutions,
  unresolved-facts + assumptions log, per-lens critique verdicts, and the provenance table.
- The **human writes/owns the final plan of record** (honest division of labor). The skill hands
  over a draft + audit trail; it does not pretend to author the doc.

---

## 5. The critique loop & its exit  `[fix B2]`

You observed convergence is rarely a problem with codex-review in practice, so we keep the machine
part simple and make the *automatic* exit depend only on data we can actually read. Codex emits
Markdown + `VERDICT:`, not a structured risk field, so a naive "ship if all residual risk <
threshold" is non-executable without a parser. We resolve it two ways, in order of preference:

**Primary (always available): all-`GO`, or explicit human acceptance.**
`MAX_ROUNDS` (default 3) counts **total panel attempts**, so the check is `round + 1 >= MAX_ROUNDS`
to escalate after the 3rd panel, not the 4th. `[fix r2/NIT2]`
```
round = 0                                    // 0-indexed panel attempt
loop:
  run the N-lens Codex panel concurrently (wait for DONE per §4)   // this is attempt (round + 1)
  if every lens VERDICT == GO:               → SHIP (deliver)
  elif round + 1 >= MAX_ROUNDS (default 3):  → ESCALATE: hand the human the unresolved log to accept/reject
  else:
     feed the prior review FILES back to Synthesize — re-review points Codex at its OWN prior
     review file (codex-review re-review discipline: don't re-state findings, let it re-verify);
     Synthesize addresses them and re-emits; round += 1
```
A human can **accept residual findings** at any round to ship early — that acceptance is recorded in
the audit trail (who/when/which findings).

**Optional automation of "sub-threshold ship".** To let the loop ship on low-risk residue *without*
a human, add a **normalization step**: each lens's instructions require a machine-readable findings
block, e.g. per finding `{lens, severity, risk, blocking, node_id, status}`. The conductor parses
those blocks (the `VERDICT:` line stays the human-facing summary) and may ship when every remaining
finding is `severity: NIT` / `risk: low`. This is opt-in precisely because it trades the
minimal-instructions purity for a parseable contract — enable it only when you want unattended
low-risk shipping.

- **Persistent unresolved-issue log** across rounds so a gap that survives is visible, not lost.
- **Human escalation** is a first-class exit, not a failure — matches "human in the loop."

---

## 6. Execution engine — how it actually runs

Two layers with a clean ownership boundary. `[fix WARN2, WARN5]`

1. **The conductor (SKILL.md, top-level Claude)** owns everything that needs the human or the Codex
   TUI: Phase 0 provenance binding + spec-quality `AskUserQuestion`, launching/awaiting the Phase 4
   Codex panel via Bash, the loop, human acceptance/escalation, and Phase 5 delivery.
2. **The Workflow script** (`scripts/orchestrate.workflow.js`) owns the deterministic core:
   Understand → Fan-out → Synthesize, with the GOAP schema as structured output. This is the
   **single execution path** `[fix WARN5]`: there is no separate "direct Agent-tool" mode.
   "Lightweight" means *fewer workstreams and fewer lenses and a smaller budget* — the same script,
   schemas, and output files — not a second code path that could diverge.

The workflow **does not** try to run Codex (workflow subagents are isolated Claude and cannot drive
the WezTerm/Codex TUI). It returns the synthesized plan; the conductor runs the panel.

### Gate ownership (resolving the r1 ambiguity) `[fix WARN2]`
- **Provenance binding + the human spec-quality question live in the conductor**, before the
  workflow is invoked.
- The workflow's first step *may* re-run the cheap spec-quality score for the record, but its only
  human-facing contract is to **return `{ blocked: true, gaps }`** — it never calls
  `AskUserQuestion`. The conductor, on a blocked return, asks the human and either aborts or
  re-invokes with the clarified spec.

### Execution state & resume  `[fix WARN3]`
The conductor persists a small state file per run:
`{ scriptPath, runId, round, review_files[], provenance }`.
On `FIXES_REQUIRED`, it re-invokes:
`Workflow({ scriptPath, resumeFromRunId: runId, args: { …, priorReviews } })` so unchanged
`agent()` calls (Understand, Fan-out) return cached and only Synthesize re-runs.
**Caveats made explicit:** `resumeFromRunId` is **same-session only**; if it is unavailable or the
run can't be resumed, the conductor **falls back to a full re-run** and marks that round in the
audit trail as a *fresh analysis round* (not a resume) so the provenance stays honest.

### Skill file layout
```
orchestrate/
  SKILL.md                     # conductor: 6 phases, when-to-use, the loop, Gate/resume contracts
  references/
    goap-schema.md             # GOAP Action Node JSON Schema + normalized-token rule (§3)
    critique-lenses.md         # the lens definitions + a minimal review-instructions template each
                               #   (test-coverage lens owns the false-green request; provenance tiering)
    synthesis-contract.md      # canonicalize / dedup / reconcile / topo-sort responsibilities (§4.3)
  scripts/
    orchestrate.workflow.js    # Workflow: Understand → Fan-out → Synthesize (returns plan)
```

---

## 7. SKILL.md frontmatter (draft)

```yaml
---
name: orchestrate
description: >
  Turn a well-specified change request (ADR / spec / issue / feature) into a
  dependency-ordered, test-first, code-grounded GOAP execution plan. Use when the user
  wants to plan a complex, multi-part or cross-cutting implementation before writing code;
  wants a TDD/test-first execution plan; wants work fanned out across code-grounded analysis
  agents and synthesized into a dependency-ordered plan; or asks to "orchestrate", "plan this
  ADR/feature", "structure this into workstreams", or "build a test-first plan". Derives its
  own workstreams from the spec + real code (does not assume fixed API/Data/UI lanes), grounds
  every step in cited source, and gates the plan through a perspective-diverse Codex critique
  panel before the human ratifies and writes the final plan of record.
---
```

---

## 8. Workflow script sketch (`scripts/orchestrate.workflow.js`)

```js
export const meta = {
  name: 'orchestrate-plan',
  description: 'Derive workstreams, fan out code-grounded GOAP analysis, synthesize a TDD plan',
  phases: [{ title: 'Understand' }, { title: 'Fan-out' }, { title: 'Synthesize' }],
}

const spec = args.spec                     // path/text of the ADR/spec
const prov = args.provenance               // { repo, branch, commit, dirty, patch, patch_hash, captured_at }

phase('Understand')
const gate = await agent(gatePrompt(spec), { schema: SPEC_QUALITY_SCHEMA })
if (!gate.ok) return { blocked: true, gaps: gate.gaps }   // conductor asks the human — never here

const ws = await agent(derivePrompt(spec, prov), { schema: WORKSTREAMS_SCHEMA })  // object, not array
if (ws.route === 'noop') return { noop: true, reason: ws.reason }   // route: 0 lanes carries its reason
const lanes = ws.workstreams   // route: 1 → single analysis; 2..8 → fan out; >8 already clamped+logged

phase('Fan-out')
const nodeSets = await parallel(lanes.map(l => () =>
  agent(analyzePrompt(l, spec, prov), { label: `analyze:${l.id}`, phase: 'Fan-out',
                                        schema: GOAP_NODES_SCHEMA })))
const nodes = nodeSets.filter(Boolean).flatMap(r => r.nodes)   // barrier: all nodes together

phase('Synthesize')
const plan = await agent(synthesizePrompt(nodes, args.priorReviews /* on re-run */),
                         { schema: SYNTHESIZED_PLAN_SCHEMA })   // canonicalize+dedup+reconcile+topo-sort
return { plan, workstreams: lanes }
```

On `FIXES_REQUIRED` the conductor re-invokes with
`{ scriptPath, resumeFromRunId: runId, args: { spec, provenance, priorReviews } }` (§6 resume
caveats apply). The synthesis prompt, on re-run, is pointed at the prior Codex review files.

---

## 9. Open questions / tradeoffs (for the reviewer to push on)

1. **Codex vs Claude for the panel.** Codex gives genuine model diversity but is heavier (WezTerm
   TUI, session management, background waits). Worth the operational weight for *every* round, or
   should later rounds use cheaper Claude-lens critics with Codex only on the final gate?
2. **Re-review resume fidelity.** Feeding the whole plan back each round vs. only the deltas. Does
   resuming synthesis with `priorReviews` preserve the "point Codex at its own prior file, don't
   restate findings" discipline, or does the changed plan confuse the re-verify?
3. **Provenance auditing cost.** The tiered policy (all high-risk + all dirty citations + a sample)
   is the current answer to O(nodes) cost — is the sample size / tiering the right dial, or should
   it be budget-driven?
4. **Human checkpoint after Understand.** Currently the human gates at intake (spec quality) and
   delivery (ratify). Add an optional approval of the *derived workstreams* before burning fan-out
   tokens, or is that friction not worth it?
5. **Normalization vs minimal-instructions.** The opt-in structured-findings block (§5) buys
   unattended low-risk shipping at the cost of over-directing Codex. Is that trade ever worth it, or
   should the loop always require all-`GO` / explicit human acceptance?
