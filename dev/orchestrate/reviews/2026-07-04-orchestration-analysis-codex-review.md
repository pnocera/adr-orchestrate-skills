# Review: orchestration analysis

Reviewed artifact: `ANALYSIS.md`
Referenced image: `orchestration.jpeg`

## BLOCKER

None. The analysis broadly matches the diagram and is usable as a critique.

## WARN

1. `ANALYSIS.md:36-41` overstates what the diagram proves about composability. The diagram shows each agent returning a GOAP-style node and the synthesis stage producing a dependency-ordered TDD plan, but it does not show machine-readable identifiers, normalized effect/precondition vocabularies, conflict rules, or enough structure to "topologically sort them into a dependency-ordered plan mechanically." As written, the analysis turns a good design intention into a stronger implementation claim.

   Suggested improvement: rephrase this as "the node shape gives Synthesize material for dependency reasoning" unless the diagram adds explicit schema fields, IDs, dependency edges, and conflict-resolution rules.

2. `ANALYSIS.md:47-49` says the critic gates the plan "before a human touches it," which conflicts with the diagram's left-side "Human in the Loop" box and the final plan note "(Written by Me)." The diagram shows the human is already part of the workflow, even if the critic gates the synthesized plan before final delivery.

   Suggested improvement: change the claim to "the critic gates the synthesized plan before final delivery" and avoid implying that the human is absent until after critique.

3. `ANALYSIS.md:51-52` says "The human owns synthesis-of-record; agents own analysis." That is plausible, but not exactly what the diagram shows. The diagram gives the formal "SYNTHESIZE" step to the workflow and says the human writes the final plan doc; it does not say the human performs synthesis or resolves conflicts.

   Suggested improvement: distinguish "human writes/owns the final plan document" from "workflow synthesizes the nodes." If human synthesis ownership is intended, recommend making that explicit in the diagram.

4. `ANALYSIS.md:67-70` treats the five workstreams as definitely hardcoded. The diagram could be read that way, but because the input scope explicitly includes multi-part implementation, cross-cutting changes, multiple workstreams, and integration impacts, these five lanes may be an example carve-up for this ADR rather than a universal fixed fan-out.

   Suggested improvement: frame this critique conditionally: "If this is meant as a reusable orchestration template, the Understand phase should derive the workstreams from the ADR and skip irrelevant lanes."

5. The analysis misses a stronger limitation: the diagram repeatedly says "real code grounded," but it does not show how agents cite evidence, bind to a branch/revision, record files inspected, or make their findings auditable. Without provenance, the synthesis stage can still inherit confident but unverifiable claims.

   Suggested improvement: add a critique that each agent output should include evidence pointers such as file paths, symbols, commit/branch, migration names, and the specific test target that validates the proposed action.

6. The analysis does not address cross-agent conflict handling. The diagram has parallel agents feeding one synthesis stage, but no explicit mechanism for incompatible effects, duplicated actions, ownership collisions, migration ordering conflicts, security-versus-UX tradeoffs, or unresolved assumptions.

   Suggested improvement: recommend adding a "reconcile conflicts / open assumptions" responsibility to Synthesize, or adding a separate arbitration step before the critic.

7. `ANALYSIS.md:90-96` calls the GOAP node "a JSON schema" and recommends "two consecutive clean passes." Both are under-supported. The diagram shows a structured-output shape, not JSON or a concrete schema, and the two-clean-pass rule is an arbitrary convergence policy that may be too expensive or still insufficient for high-risk plans.

   Suggested improvement: say "could be implemented as a schema" and recommend explicit exit criteria: max iterations, risk threshold, unresolved-issue log, and human escalation for persistent gaps.

## NIT

1. `ANALYSIS.md:81-82` catches the critic-title typo, but the quoted typo is inaccurate. The image reads "Copendeness Critic," not "Copeness Critic."

   Suggested improvement: quote the misspelling exactly, then suggest "Completeness Critic."

2. `ANALYSIS.md:83-84` says the green shield icon under the ADR panel has no label and reads as decorative. That is a fair accessibility/readability nit, but visually it likely reinforces "well-specified / survived veto + re-review," so the critique is slightly stronger than needed.

   Suggested improvement: phrase it as "consider labeling the shield or tying it visually to the validation text" rather than implying it is unexplained.

3. The analysis praises the bottom pipeline as "graspable in one pass" but does not mention that the top dashed line and loop arrows are visually ambiguous. The top dashed path appears to connect the initial ADR context to the final plan, while the lower dashed loop carries "issues / gaps / risks" back to Synthesize; the difference is understandable but easy to skim past.

   Suggested improvement: add a small visual-clarity note recommending distinct labels or line styles for the main flow, human oversight path, and critique loop.

## Overall

The analysis is fair and mostly accurate about the diagram's intended workflow: well-specified ADR input, parallel code-grounded agents, GOAP-shaped outputs, synthesis into a dependency-ordered TDD plan, adversarial critique, and human-written final plan. Its strongest critiques are the missing loop termination condition and the single critic as a review bottleneck.

The main fixes are to remove implementation-level overclaims, especially "mechanical" topological sorting and "JSON schema," and to add the more consequential omissions around evidence provenance and conflict reconciliation. With those changes, the critique would be both sharper and more faithful to the actual diagram.

VERDICT: FIXES_REQUIRED
