# Why this skill is shaped the way it is

This skill implements a fan-out → synthesize → critique planning workflow, but with the specific
failure modes of a *naïve* version deliberately engineered out. Each design choice below answers a
concrete weakness. (This is the self-contained rationale; the fuller source design + the multi-round
review trail that hardened it live with the source repo, not in the deployed skill.)

## The critique it started from

A naïve orchestration diagram fans a fixed set of lanes (API / Data / UI / Auth / Infra) out to
analysis agents, each returning a GOAP node (Preconditions → Action → Effects → Test-first), then
synthesizes a plan and runs it past a *single* "completeness critic" that loops back on issues. That
shape is sound in the spine but has six holes — this skill closes each:

| Weakness in the naïve version | What this skill does instead |
|---|---|
| **Fixed workstreams** — spawns lanes a change doesn't need, burning tokens finding nothing. | **Derives** the workstreams from the spec + real code (Phase 1); `0..8` lanes, irrelevant ones never spawned; a pure migration is one `data` lane. |
| **No provenance** — "real-code-grounded" is asserted, not proven; a confident-but-wrong claim inherits the plan's authority. | Every GOAP node **requires `evidence`** (path/lines, symbol) and a concrete test target; dirty-worktree runs require a per-citation `content_hash`; a dedicated **provenance lens** audits citations against source. |
| **No conflict handling** — five agents feed one synthesis with nothing reconciling incompatible outputs. | Synthesis has an explicit **canonicalize → dedup → reconcile → topo-sort** contract; conflicts (migration order, ownership, tradeoffs) are logged with resolutions or escalated. |
| **Single critic = single point of failure** — one skeptic with a checklist misses what's outside its view. | A **perspective-diverse Codex panel** (correctness / integration / test-coverage / provenance), independent model, run concurrently — the whole value is the perspective the author can't have. |
| **No loop termination** — the critique arrow is ambiguous: run once, or churn. | Explicit bounded loop: all-`GO` or human acceptance, `MAX_ROUNDS` cap, human escalation, persistent unresolved log. |
| **"Well-specified" hand-waved** — output quality depends entirely on the input, and that gate is drawn as already-passed. | An explicit **Phase 0 spec-quality gate**; an under-specified spec is surfaced to the human, not silently structured into a confident garbage plan. |

## Two structural invariants worth calling out

- **Preconditions are split by source.** A dependency on another node's effect is a graph edge
  (`requires_effects`, feeds the topo-sort). An already-true fact (`requires_existing_facts`) is a
  recorded, evidenced assertion — **not** an edge. Conflating them makes the sort report valid plans
  as "missing a dependency" or tempts agents to fabricate nodes to satisfy a token. See
  `goap-schema.md`.
- **The plan's ordering is *verified*, not just annotated.** The workflow's `planProblems` check
  builds an `effect token → producer` map and requires every `requires_effects` token to resolve to a
  producer that is in the consumer's `depends_on` and ordered earlier — otherwise it blocks (after one
  corrective pass). That is the difference between "a plan with dependency labels" and "a
  dependency-ordered plan." See `synthesis-contract.md`.

## Division of labor (kept honest)

The workflow *synthesizes* the nodes and produces a ratifiable draft + full audit trail; the **human
writes and owns the final plan of record**. The skill does not pretend to author the plan — it
produces the buildable graph and the evidence, and hands over.
