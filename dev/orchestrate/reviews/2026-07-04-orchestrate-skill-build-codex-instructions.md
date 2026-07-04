# Review request

Please review the **implemented Claude Code skill** in `/home/pierre/Tools/orchestration/skill/`.

## What it is

`orchestrate` is a skill that turns a well-specified change request (ADR / spec / issue) into a
dependency-ordered, test-first, code-grounded implementation plan. It is built from the design at
`/home/pierre/Tools/orchestration/DESIGN.md` (which you already reviewed to a GO across two rounds).
This is now the concrete build of that design — verify the implementation actually delivers what the
design promised, and find where code/instructions diverge from it or would break at runtime.

Files (read them all):
- `skill/SKILL.md` — the conductor instructions (the six phases, the Codex critique loop, resume).
- `skill/references/goap-schema.md` — the JSON Schemas + the normalized-token rule.
- `skill/references/critique-lenses.md` — the Codex critique lenses + templates.
- `skill/references/synthesis-contract.md` — the synthesis responsibilities.
- `skill/scripts/orchestrate.workflow.js` — the runnable Workflow script (Understand → Fan-out →
  Synthesize). It is plain JS run by a workflow engine that provides `agent()`, `parallel()`,
  `phase()`, `log()`, and `args` as globals and wraps the body in an async context (so top-level
  `await` and `return` are intentional and legal there — `node --check` on the raw file will
  mis-flag them; it passes when the body is wrapped in an async IIFE).

## Context to verify against (read as needed, don't trust my summary)

- `/home/pierre/Tools/orchestration/ANALYSIS.md` — the critique the design/skill claims to implement.
- `/home/pierre/.claude/skills/codex-review/SKILL.md` and its `scripts/codex_session.sh` — the
  review helper the skill drives; the skill's "completion signal" handling and the deterministic
  session-name fallback depend on how that helper actually behaves.

## What I want

Discover the real weaknesses yourself — schema/instruction/script inconsistencies, anything in the
workflow script that would throw or silently misbehave, gaps between SKILL.md and the reference docs,
the GOAP schemas being too loose or too strict, the critique-loop/resume contract being unworkable
against the real `codex_session.sh`, and anything the design promised that the build quietly drops.
Check the fields agents are asked to produce are actually consistent across the four docs and the
script (e.g. token names, provenance fields, the workstreams object route).

Every finding (BLOCKER / WARN / NIT) with a concrete, actionable fix. End with a final line that is
exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
