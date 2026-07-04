# Review - ADR Analysis r3

## Findings

- WARN [ADR_ANALYSIS.md:137](../ADR_ANALYSIS.md:137), [ADR_ANALYSIS.md:179](../ADR_ANALYSIS.md:179): The verification-mode boundary is still slightly reopened as an "open question." Section 4 makes the right concrete rule for `code-change` ADRs: at least one acceptance criterion must be `automated-test`-shaped. But Section 6.3 asks whether to accept a strong `metric/SLO` "as the seed," which can be read as allowing a code-changing ADR with no automated-test-shaped criterion. That conflicts with the `orchestrate` contract that every fan-out node carries a required `test_to_write_first` with `unit` / `integration` / `e2e` kind ([goap-schema.md:95](../../orchestrate/references/goap-schema.md:95), [goap-schema.md:129](../../orchestrate/references/goap-schema.md:129)). Fix: keep the Section 4 rule as non-negotiable for `code-change` ADRs, and narrow Section 6.3 to implementation tuning such as how the skill elicits/escalates when only metric/SLO criteria are supplied. A `metric/SLO` criterion may complement the automated-test-shaped criterion, but should not replace it for a code-change handoff.

## Re-check Summary

- r2 WARN: rubric authority is closed. r3 chooses one concrete authority, `skills/orchestrate/references/spec-quality.md`, has `goap-schema.md` link rather than restate, keeps the workflow prompt copy only because it must be embedded, and specifies a drift-check test.
- r2 WARN: the inverted Nygard-core rule is closed. r3 now requires and elicits `Status`, `Context`, `Decision`, `Consequences`, immutability/supersession, and one decision per record, while reserving the "never reject" rule for default repo convention deviations.
- Grounding against `orchestrate/SKILL.md` and `goap-schema.md` otherwise matches: Phase 0 uses the five listed rubric dimensions, `spec` plus `spec_path` is the consumption shape, `route:"noop"` exists for no-code changes, and downstream planning requires concrete seeds plus test-first GOAP nodes.

## Overall

r3 resolves the two r2 findings substantively. The remaining issue is narrow, but it is still a behavioral contract ambiguity in the analysis: the build should not leave room for code-change ADRs to bypass the automated-test-shaped acceptance criterion that makes the `orchestrate` handoff reliable.

VERDICT: FIXES_REQUIRED
