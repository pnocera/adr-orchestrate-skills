# Review

## Findings

### WARN: Missing-ledger write behavior is no longer pinned

`DESIGN.md:128-142` defines discovery and says defaults apply when nothing is found, and `DESIGN.md:170-173` then writes to the resolved path. The no-ledger branch never asks before creating the default ADR location, index, or convention. That reopens the write-affecting ambiguity the earlier review asked to pin: `ADR_ANALYSIS.md:121-128` requires ledger/convention discovery and says the skill should ask before creating a ledger, while `DESIGN.md:248-252` now claims only prompt-tuning remains open. As written, an implementation could silently create `docs/adr/NNN-<slug>.md` or scaffold an index in a repo with no ADR practice, even though that is user-visible write behavior beyond drafting a single ADR.

Fix: add an explicit no-ledger branch in Phase 0 or Phase 1: when no ADR ledger/convention is discovered, ask the user before creating a default ADR path or any index/scaffold. Pin the default, e.g. create only the single ADR file at the confirmed path, and create an index/ledger scaffold only after explicit confirmation. Then keep `resolved path` in Phase 3 tied to that answer.

## Prior Findings Rechecked

- The r2 BLOCKER is resolved. `DESIGN.md:81-119` now makes the Phase-0 rubric a single authored JSON block, generates both gate blocks from it, and checks both the doc and workflow regions against regenerated output. `DESIGN.md:96-98` and `DESIGN.md:175-180` also keep the automated-test and anchor checks outside the Phase-0 score.
- The r2 WARN is resolved. `DESIGN.md:163-168` now requires CodeGraph first when `discovery.has_codegraph` is true, with `rg`/glob/read only as fallback.
- The r2 NIT is resolved for the source/documentation edits. `DESIGN.md:100-107` lists the four coordinated files, including `orchestrate/SKILL.md`, and `DESIGN.md:109-116` separately pins the drift test command as a pre-ship gate.

VERDICT: FIXES_REQUIRED
