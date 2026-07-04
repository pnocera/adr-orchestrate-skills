# Review request

Review the **implemented `adr` skill** plus its coordinated change to the sibling `orchestrate` skill.

## What it is

`adr` is an interactive Claude Code skill that helps a user author a well-specified ADR to feed the
`orchestrate` planning skill. It is built from the design
`/home/pierre/Tools/orchestration/skills/adr/DESIGN.md` (reviewed by you to `VERDICT: GO` across four
rounds). Verify the build faithfully realizes that design and find where it diverges or would break.

### Files to review

**The `adr` skill** (`/home/pierre/Tools/orchestration/skills/adr/`):
- `SKILL.md` — the conductor (preflight + 6 phases: discovery → intake/classify → elicitation → draft →
  self-check → handoff).
- `references/adr-template.md`, `references/verification-modes.md`, `references/reformulation-patterns.md`.
- `scripts/discover-adr-convention.sh` — read-only repo/ledger detection (Bash + embedded python; prints JSON).

**The coordinated change to `orchestrate`** (the single-source-of-truth for the spec-quality rubric):
- `/home/pierre/Tools/orchestration/skills/orchestrate/references/spec-quality.md` — NEW: the one
  authored JSON rubric + a generated sentinel gate block.
- `/home/pierre/Tools/orchestration/skills/orchestrate/scripts/orchestrate.workflow.js` — the gate prompt
  now embeds a `RUBRIC_GATE` constant between `// rubric:gate:begin/end`, interpolated into `gatePrompt`.
- `/home/pierre/Tools/orchestration/skills/orchestrate/references/goap-schema.md` — rubric line now links
  to `spec-quality.md` instead of restating it.
- `/home/pierre/Tools/orchestration/skills/orchestrate/SKILL.md` — reference list updated.
- `/home/pierre/Tools/orchestration/skills/orchestrate/tests/rubric-drift.sh` — NEW: regenerates the gate
  block from the JSON and asserts BOTH the doc block and the workflow region match.

## Validation already run (all green)
- `bash skills/orchestrate/tests/rubric-drift.sh` → OK (and it fails when either copy is tampered).
- `bash -n` on both scripts; `node --check` on the workflow (wrapped in an async IIFE, since the engine
  wraps the body — top-level await/return are intentional).
- `discover-adr-convention.sh` tested on a no-ledger repo and a fixture ledger.

## What I want

Discover the build's real weaknesses: does the conductor faithfully implement the GO'd design; is the
rubric genuinely single-sourced (no drift-prone copy anywhere, including the `adr` reference docs); is
the drift test's extraction/generation robust (could it pass on a real divergence, or falsely fail); is
`discover-adr-convention.sh` correct and safe (read-only, sane detection, JSON schema as designed); does
the handoff correctly go through `orchestrate`'s conductor; and anything that would break at runtime.

Verify against source, not my prose. Every finding (BLOCKER / WARN / NIT) with a concrete fix. End with
a final line that is exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
