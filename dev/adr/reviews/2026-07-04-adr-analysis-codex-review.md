# Review - ADR Analysis

## Findings

- WARN [ADR_ANALYSIS.md:87](../ADR_ANALYSIS.md:87), [ADR_ANALYSIS.md:112](../ADR_ANALYSIS.md:112): The proposed `references/spec-quality.md` undermines the DRY rule the analysis argues for. `orchestrate` already has the Phase 0 rubric in the workflow prompt and schema docs, and its docs say the workflow script is the runnable source of truth. A new `adr/references/spec-quality.md` becomes a third copy unless it is generated from, or directly shared with, that source. Fix: revise Section 4 and Section 6.1 to name one authority explicitly: either extract a shared rubric consumed by both skills, or make `adr` read/cite `orchestrate`'s gate rubric and add a drift check; remove the independent-copy proposal.

- WARN [ADR_ANALYSIS.md:21](../ADR_ANALYSIS.md:21), [ADR_ANALYSIS.md:50](../ADR_ANALYSIS.md:50), [ADR_ANALYSIS.md:89](../ADR_ANALYSIS.md:89): The analysis treats the ADR skill as always producing an `orchestrate`-ready implementation spec, but `orchestrate` supports a `route:"noop"` path for docs-only or no-code changes, and a valid ADR may record a policy or architecture decision with no immediate code change. Without a handoff classification, the future skill can over-spec implementation criteria for non-implementation decisions or run `orchestrate` when no plan is warranted. Fix: add an "orchestrate handoff suitability" gate: classify the ADR as `code-change`, `docs-only/no-op`, or `not-ready`; only promise `spec_path` handoff for `code-change`; for no-op decisions, produce the ADR and state that `orchestrate` should not be run or is expected to no-op.

- WARN [ADR_ANALYSIS.md:73](../ADR_ANALYSIS.md:73), [ADR_ANALYSIS.md:130](../ADR_ANALYSIS.md:130): The code-grounding boundary is left too open. `orchestrate` derives workstreams from a code survey and requires each lane to have concrete seeds, so the ADR skill should not pre-plan lanes; but it does need enough repo reality to avoid abstract questions and to support supersession/DRY checks. Fix: define a thin grounding contract: detect `.codegraph`; inspect existing ADR conventions and related decisions; identify likely affected files/symbols and current constraints as anchors only; cap anchor count; never emit ordered implementation steps or lane decomposition.

- WARN [ADR_ANALYSIS.md:108](../ADR_ANALYSIS.md:108), [ADR_ANALYSIS.md:135](../ADR_ANALYSIS.md:135): The ADR-as-DRY rule is right, but the proposed shape does not say how the skill will enforce it. Without discovering the existing ADR ledger, the skill cannot know whether to link, supersede, amend, or reject a duplicate decision. Fix: add mandatory ADR-ledger discovery before drafting: locate the repo's ADR directory/index, search for related decisions, ask whether this ADR is new/amends/supersedes, and emit `Related ADRs` / `Supersedes` metadata. If no ledger exists, ask before creating one and default according to repo convention.

- WARN [ADR_ANALYSIS.md:47](../ADR_ANALYSIS.md:47), [ADR_ANALYSIS.md:71](../ADR_ANALYSIS.md:71), [ADR_ANALYSIS.md:137](../ADR_ANALYSIS.md:137): "Testable" is correct pressure for `orchestrate`'s TDD contract, but it is too narrow as written. Some valid ADR acceptance criteria are qualitative, operational, or governance-oriented and will not map cleanly to a first failing unit/integration/e2e test; forcing them into test syntax can distort the decision. Fix: require every criterion to be verifiable and label the verification mode (`automated test`, `metric/SLO`, `manual review`, `migration check`, `policy signoff`). For code-changing ADRs, require at least one criterion that can seed `test_to_write_first`; for qualitative criteria, require observable evidence and an owner.

- WARN [ADR_ANALYSIS.md:35](../ADR_ANALYSIS.md:35), [ADR_ANALYSIS.md:89](../ADR_ANALYSIS.md:89), [ADR_ANALYSIS.md:135](../ADR_ANALYSIS.md:135): Path, numbering, and status are treated as both defaults and open questions. Hard-coding `docs/adr/NNN-<slug>.md` and `status: proposed` could fight repositories that use `adr/`, MADR, a custom template, `accepted` at creation, or an ADR index. Fix: make convention discovery part of Section 4: inspect existing ADR files/templates; derive the next number from existing files; preserve the repo's status vocabulary; only fall back to `docs/adr/NNN-<slug>.md` when no convention exists.

- NIT [ADR_ANALYSIS.md:21](../ADR_ANALYSIS.md:21): "The gate is a formality" undersells the authority of Phase 0. Even if `adr` self-checks, `orchestrate`'s gate remains the contract. Fix: rephrase this as "expected to pass cleanly" and explicitly keep Phase 0 authoritative.

- NIT [ADR_ANALYSIS.md:35](../ADR_ANALYSIS.md:35): "Nygard" is doing a little too much work. Status/context/decision/consequences and one decision per record are core ADR concerns; numbering, dating, and path layout are common repository conventions. Fix: separate "Nygard core" from "repo convention/default" so the future skill does not reject valid ADR formats.

- NIT [ADR_ANALYSIS.md:64](../ADR_ANALYSIS.md:64): The `tete dans le guidon` / `codex-review` reference imports context that is not otherwise needed for this design analysis. Fix: either cite that dependency explicitly or replace it with a plain statement about author blind spots.

## DRY/SOLID Judgment

The DRY/SOLID conclusion is mostly right. SOLID should not organize ADR authoring; allowing a specific SOLID principle as a user-supplied implementation constraint is enough. DRY is worth invoking only in the two concrete ways named, but the single-source-of-truth point needs to become a hard design decision before building; otherwise Section 4 recreates the drift risk Section 5 identifies.

## Overall

The framing is sound: the skill should front-load specification quality for `orchestrate`, and the analysis correctly identifies the Phase 0 rubric, `spec` + `spec_path` consumption shape, workstream seeds, and test-first pressure. The required fixes are boundary-setting before design: what qualifies for handoff, where the rubric lives, how repo ADR conventions are discovered, and how much code grounding is allowed.

VERDICT: FIXES_REQUIRED
