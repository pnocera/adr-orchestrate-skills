# Review - ADR Analysis r2

## Findings

- WARN [ADR_ANALYSIS.md:103](../ADR_ANALYSIS.md:103), [ADR_ANALYSIS.md:161](../ADR_ANALYSIS.md:161): The r1 rubric-DRY finding is only partially closed. r2 correctly forbids an independent `adr/references/spec-quality.md`, but it still leaves the concrete authority as a choice between "extract `orchestrate`'s Phase 0 rubric into one shared statement" and "have `adr` reference `orchestrate`'s rubric directly", then keeps that same choice open in Section 6.1. The grounding context makes this choice load-bearing: `orchestrate` says the workflow script is the runnable source of truth, while the rubric text currently appears both in `goap-schema.md` and in the workflow gate prompt. Fix: make the analysis choose one concrete authority now, e.g. extract the Phase 0 rubric into a shared source consumed by the workflow, docs, and `adr`, or explicitly make the workflow/shared extracted rubric canonical and have `adr` read that. Define the drift check concretely (for example, a CI/test check that documentation and workflow references match the canonical rubric), and remove Section 6.1 as an open design question or narrow it to post-decision implementation details.

- WARN [ADR_ANALYSIS.md:43](../ADR_ANALYSIS.md:43), [ADR_ANALYSIS.md:45](../ADR_ANALYSIS.md:45): The Nygard-core fix introduces a reversed requirement. After declaring `Status`, `Context`, `Decision`, `Consequences`, immutability/supersession, and one-decision-per-record as invariant ADR core, the text says the skill "must never reject an ADR for lacking these." That contradicts the invariant-core claim and would let the future skill accept records that are not well-formed ADRs. Fix: change this to require or elicit the core ADR elements, and reserve the "must never reject" rule for missing repo-specific conventions such as path, numbering, status vocabulary, dating, or template style.

## Re-check Summary

- r1 WARN: independent `spec-quality.md` copy/drift risk is improved but not fully closed; see finding above.
- r1 WARN: handoff classification is closed. r2 now gates `code-change`, `docs-only / no-op`, and `not-ready` before promising `orchestrate` handoff.
- r1 WARN: grounding boundary is closed. r2 limits `adr` to capped anchors and explicitly forbids implementation steps or lane decomposition.
- r1 WARN: ADR-ledger enforcement is closed. r2 mandates ledger discovery, related/overlapping decision search, and `Related ADRs` / `Supersedes` metadata.
- r1 WARN: "testable" being too narrow is closed. r2 requires verifiable criteria with labelled modes and keeps automated-test pressure only for code-changing ADRs.
- r1 WARN: convention discovery is closed. r2 separates discovered repo convention from fallback defaults.
- r1 NIT: Phase 0 authority wording is closed. r2 says the ADR is expected to pass Phase 0 and keeps Phase 0 authoritative.
- r1 NIT: Nygard core vs repo convention is mostly addressed, but the inverted "never reject for lacking these" sentence leaves a concrete defect; see finding above.
- r1 NIT: the unnecessary `tete dans le guidon` / `codex-review` context is closed.

## Overall

This is a materially stronger analysis than r1. The handoff, ledger, convention, grounding, and verifiability boundaries are now specific enough to guide a build. The remaining issues are narrow but still worth fixing before implementation because they affect the two contracts most likely to drift or be misread: where the Phase 0 rubric lives, and what the ADR core requires.

VERDICT: FIXES_REQUIRED
