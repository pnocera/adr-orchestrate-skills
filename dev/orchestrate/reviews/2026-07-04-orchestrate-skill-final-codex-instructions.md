# Final review request — whole skill, fresh eyes

Give a holistic, final review of the complete Claude Code skill in
`/home/pierre/Tools/orchestration/skill/`. Treat it as a fresh reviewer would — read the whole thing
end to end and judge whether it hangs together as a deployable, self-contained skill, not just
whether individual pieces are correct.

## What it is

`orchestrate` turns a well-specified change request (ADR / spec / issue) into a dependency-ordered,
test-first, code-grounded implementation plan: a conductor (SKILL.md, top-level Claude) derives
workstreams, fans out code-grounded analysis via a Workflow script, synthesizes a plan, and gates it
through a perspective-diverse Codex critique panel before a human ratifies it. It is meant to be
copied to `~/.claude/skills/orchestrate/` and run standalone — nothing outside the skill folder
should be required at runtime.

Files (read them all): `skill/SKILL.md`, `skill/references/{rationale,goap-schema,critique-lenses,
synthesis-contract}.md`, `skill/scripts/orchestrate.workflow.js`.

The workflow script is plain JS run by an engine that provides `agent()`, `parallel()`, `phase()`,
`log()`, `args` as globals and wraps the body in an async context, so top-level `await`/`return` are
intentional (a raw `node --check` mis-flags them; it passes when wrapped in an async IIFE).

## What I want

Look for whatever a fresh reviewer would: internal contradictions across the five docs and the
script; anything that would break or under-deliver at runtime; self-containment gaps (references that
escape the skill root, or assumed context that isn't bundled); places where SKILL.md and the
references disagree; the schemas being too loose or too strict; the critique-loop / resume / escalation
contract being unworkable against the real `codex-review` helper
(`/home/pierre/.claude/skills/codex-review/scripts/codex_session.sh`); and whether the skill's own
description would trigger it appropriately. Discover the problems yourself.

Every finding (BLOCKER / WARN / NIT) with a concrete, actionable fix. End with a final line that is
exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
