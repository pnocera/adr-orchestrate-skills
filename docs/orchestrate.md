# Using `orchestrate`

Turn a **well-specified** change request (an ADR / spec / issue) into a **dependency-ordered,
test-first, code-grounded execution plan** — then you ratify it and write the plan of record.

## When to use it
- You have a well-specified, multi-part or cross-cutting change and want a build plan *before* writing
  code.
- You want a test-first (TDD) plan whose steps are grounded in real code and ordered by dependency.

**Not for:** a one-line fix, a pure question, or work with no code surface. The fan-out only pays off
when the change spans several concerns and the ordering/tests are non-obvious.

## Before you run it
`orchestrate` preflights its dependencies and fails fast if any are missing:
- the **`codex-review`** skill (bundled in this repo's `skills/`, resolved as a sibling),
- **`wezterm`** and the **`codex`** CLI on your PATH (the critique panel runs real Codex sessions).

The input quality is everything: a vague spec is **blocked** at Phase 0. The easiest way to get a spec
that passes is to write it with the [`adr`](./adr.md) skill first.

## How to invoke

> "Plan this ADR: docs/adr/0007-use-redis-sessions.md"
> "Orchestrate a build plan for &lt;paste your spec&gt;."

If you give it a file path, it reads the file; if you paste text, persist it (the skill handles this)
so citations stay auditable.

## What happens

You (top-level Claude) are the **conductor**; a deterministic Workflow does the heavy lifting:

1. **Gate + provenance** — binds the run to a commit (snapshots a dirty worktree so citations are
   replayable), and **scores the spec** against the five-dimension "well-specified" rubric. If it's too
   vague, it stops and hands you the gaps to fix.
2. **Understand → derive workstreams** — surveys the real code and *derives* the lanes this specific
   change needs (it does **not** assume a fixed API/Data/UI carve-up; a pure migration is one lane).
3. **Fan-out** — one code-grounded analysis agent per workstream, each returning **GOAP action nodes**:
   `Preconditions → Action → Effects → Test-to-write-first`, every claim carrying evidence (file/symbol/
   lines).
4. **Synthesize** — canonicalizes tokens, dedups, **reconciles conflicts**, and topologically sorts the
   nodes into a dependency-ordered plan (verifying every dependency edge is real).
5. **Critique panel** — a **perspective-diverse Codex panel** (correctness / integration /
   test-coverage / provenance) reviews the plan concurrently; findings loop back to synthesis until the
   panel is clean (or you accept residual findings, or it escalates).
6. **Deliver** — you get a ratifiable package: the ordered TDD plan, the conflict/assumption log, the
   critique verdicts, and the provenance table. **You** write and own the final plan of record.

## Output
A dependency-ordered, test-first plan where each step names the failing test to write first and cites
the code it touches — plus the audit trail (evidence, conflicts, critique). It is a plan you ratify,
not code it writes.

## Tips
- Run it from inside the target git repo (it binds provenance from git).
- Commit or stash first if you can — a clean worktree gives the cleanest audit anchor; a dirty one is
  snapshotted but makes the provenance lens mandatory.
- "Lightweight" isn't a separate mode — it's the same workflow with fewer workstreams/lenses. Let the
  skill scale to the change.
- If the panel keeps looping, it will escalate to you with the unresolved log rather than churn forever.

## Requirements
- **Claude Code** and its **Workflow** tool (multi-agent orchestration) — https://claude.com/claude-code
- The **`codex-review`** skill (bundled), the **`codex`** CLI (https://github.com/openai/codex), and
  **WezTerm** (https://wezterm.org) — for the critique panel.
- **CodeGraph** (`codegraph`) — *optional*, https://www.npmjs.com/package/@colbymchenry/codegraph. Used
  for higher-fidelity code grounding when a `.codegraph/` index exists; falls back to `grep`/`glob`.
