# Review request

Review the design at `/home/pierre/Tools/orchestration/skills/adr/DESIGN.md`.

## What it is

It is the **design for a Claude Code skill** named `adr` that helps a user author a well-specified ADR
to feed the sibling `orchestrate` skill. It is built from the analysis
`/home/pierre/Tools/orchestration/skills/adr/ADR_ANALYSIS.md` (already reviewed by you to `VERDICT: GO`
across four rounds) — the design should faithfully realize the boundary decisions that analysis fixed
(handoff classification, a single shared spec-quality rubric + drift check, ADR-ledger/convention
discovery, a thin grounding contract, verifiable acceptance criteria with a non-negotiable
automated-test rule for code-change ADRs, DRY-yes/SOLID-no).

Grounding context (verify against it — don't trust the design's summary):
- `/home/pierre/Tools/orchestration/skills/adr/ADR_ANALYSIS.md` — the GO'd analysis this design realizes.
- `/home/pierre/Tools/orchestration/skills/orchestrate/SKILL.md` and
  `/home/pierre/Tools/orchestration/skills/orchestrate/references/goap-schema.md` — the sibling skill
  the design coordinates with (the shared-rubric extraction, `spec` + `spec_path` handoff, the
  `route:"noop"` path, and the required `test_to_write_first` on every GOAP node).

## What I want

Discover the design's real weaknesses yourself: does it faithfully realize the GO'd analysis or quietly
drop/contradict a decision; is the conductor-not-workflow choice and the peer-dependency-on-orchestrate
model sound; is the coordinated three-edit change to `orchestrate` (extract rubric, de-dup goap-schema,
drift-check test) correct and safe; are the discovery/grounding/handoff mechanics workable; and anything
that would break or under-deliver when built. Push on §8 and on anything I did not think to ask.

Every finding (BLOCKER / WARN / NIT) with a concrete, actionable fix. End with a final line that is
exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
