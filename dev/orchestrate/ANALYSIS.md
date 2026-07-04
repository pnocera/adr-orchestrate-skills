# Analysis — `orchestration.jpeg`

A critique of the ORCHESTRATION workflow diagram
("Complex work. Structured thinking. Test-first execution.")

---

## What the diagram shows

- **Input:** ADR-227, *well-specified* (survived veto + re-review). Scope: multi-part
  implementation, cross-cutting changes, multiple workstreams, integration impacts.
- **Human in the loop:** stays in the loop and writes the final plan doc.
- **Fan out:** 5 code-grounded analysis agents — API & Services, Data & Migrations,
  UI/UX, Auth & Security, Infra & Ops. Each analyzes *real code*.
- **Per-agent output:** a **GOAP Action Node** — `Preconditions → Action → Effects →
  Test-to-write-first`.
- **Synthesize:** dependency-ordered, test-first, integrated-across-workstreams,
  real-code-grounded, implementation-ready TDD plan.
- **Adversarial:** a Completeness Critic checking missing deps / uncovered risks /
  edge cases / integration gaps / test completeness. Loops `issues / gaps / risks`
  back to Synthesize.
- **Final plan (written by the human):** GOAP-structured TDD execution plan —
  actionable, tests-first, clearly sequenced, done criteria, ready to execute.
- **Bottom pipeline:** Understand → Analyze in Parallel → Structure → Synthesize →
  Critique → Deliver.

---

## What works

**The spine is sound.** Understand → fan-out → structure → synthesize → critique →
deliver is exactly how you get leverage out of parallel agents. The bottom pipeline
strip restates it linearly — the whole flow is graspable in one pass before diving
into the detailed panels.

**GOAP Action Nodes as the agent contract is the best idea here.** Forcing every
agent to return `Preconditions → Action → Effects → Test-to-write-first` makes the
outputs *composable*. Because each node declares preconditions and effects, the node
shape gives Synthesize the material to reason about dependencies rather than making an
agent hand-wave the ordering. That's the difference between "5 agents wrote 5 essays"
and "5 agents produced a buildable graph." (Caveat: the diagram shows the *shape*, not
machine-readable IDs, a normalized precondition/effect vocabulary, or conflict rules —
so the "mechanically sortable" property is an implementation goal the node shape *enables*,
not something the diagram proves.)

**Test-first is baked into the node, not bolted on.** "Test to Write First" lives
*inside* every action node rather than as a separate QA phase — the right altitude, and
consistently checked green across every agent panel.

**The adversarial critic loops back, not forward.** The `issues / gaps / risks` arrow
returns Critique → Synthesize (not → Deliver). The completeness critic gates the
synthesized plan before *final delivery* — the human is already in the loop from the
start (left-side box), so this isn't "before a human touches it," it's a quality gate on
the machine-synthesized plan before the human signs off and writes the doc.

**Human-in-the-loop is honest about its role.** The workflow performs the formal
SYNTHESIZE step; the human *writes and owns the final plan document* ("Written by Me").
That's a clear division — machine synthesizes the nodes, human ratifies and authors the
plan of record. (Whether the human also *resolves conflicts* between agent outputs is
left implicit; see below.)

---

## What I'd push on

**One critique agent is a single point of failure.** The Completeness Critic checks
five things but it's *one* agent and the only adversary. One skeptic with a five-item
checklist is weaker than N independent skeptics each given a distinct lens. A
plausible-but-incomplete plan can slide past a single reviewer. Fan the critique out.

**No termination condition on the loop.** The Critique → Synthesize arrow implies
iteration but shows no "loop until K clean rounds" or budget. As drawn it's ambiguous
whether it runs once or converges — so it either under-checks (one pass) or could churn.

**The five workstreams may be fixed.** API / Data / UI / Auth / Infra is a sensible
carve-up — but it's ambiguous whether it's a reusable *template* or just the lanes this
particular ADR happened to need (its scope does list multiple workstreams). *If* it's
meant as a reusable orchestration template, the "Understand" step should *derive* the
fan-out from the ADR and skip irrelevant lanes — otherwise a pure data-model migration
spawns three agents that burn tokens finding nothing. If it's example-specific, this
isn't a flaw, just under-labeled.

**No evidence/provenance model — this is the omission I'd rank highest.** The diagram
says "real code grounded" in several places, but shows nothing about *how* agents prove
it: no file/symbol citations, no branch or commit binding, no record of what was
inspected, no link from an action to the specific test target that validates it. Without
provenance, a confident-but-unverifiable claim flows straight into synthesis and inherits
the plan's authority. Each GOAP node should carry evidence pointers (paths, symbols,
migration names, commit/branch, the exact test target).

**No cross-agent conflict handling.** Five parallel agents feed one synthesis stage, but
nothing in the diagram reconciles *incompatible* outputs: duplicated actions, migration
ordering conflicts, ownership collisions, security-vs-UX tradeoffs, or contradictory
assumptions. Synthesize needs an explicit "reconcile conflicts / surface open
assumptions" responsibility — or a dedicated arbitration step before the critic — or the
first place a conflict surfaces is mid-execution.

**"Survived veto + re-review" is doing a lot of quiet work.** Output quality depends
entirely on the ADR being well-specified going in, and that gate is shown as
already-passed. It's the most important precondition and the least detailed part of the
diagram. Garbage ADR → confidently-structured garbage plan.

---

## Nits

- **Typo:** the panel header reads "Copendeness Critic" → should be **Completeness
  Critic**. Worth fixing on a hero graphic.
- The green shield icon under the ADR panel (bottom-left) is unlabeled — it likely
  reinforces "well-specified / survived veto + re-review," but consider labeling it or
  tying it visually to that validation text so the meaning isn't left to inference.
- The three dashed paths (top ADR→final-plan context line, the human-oversight path, and
  the lower "issues / gaps / risks" critique loop) are easy to conflate on a skim.
  Distinct line styles or labels for main-flow vs. oversight vs. critique-loop would make
  the topology unambiguous.

---

## Meta observation

This is almost exactly the orchestration model worth reaching for with a workflow
engine: fan-out with a structured-output shape per agent (the GOAP node could be
implemented directly as a schema), a synthesis barrier, then an adversarial verify stage.
The one place instinct differs from the diagram is the critique — make it a
**perspective-diverse panel** (correctness / integration / test-coverage as separate
verifiers running concurrently) rather than a single completeness critic.

And give the critique loop **explicit exit criteria** rather than an open-ended arrow:
a max-iteration cap, a risk threshold below which the plan ships, a persistent
unresolved-issue log, and human escalation when a gap survives N rounds. (A blanket
"loop until two clean passes" is tempting but arbitrary — too expensive for low-risk
plans and possibly still insufficient for high-risk ones; the exit condition should be
tied to residual risk, not a fixed pass count.)
