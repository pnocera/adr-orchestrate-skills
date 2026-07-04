# Using `adr`

Author a **well-specified Architecture Decision Record** — one decision, with context, consequences,
and *verifiable* acceptance criteria — that's ready to feed `orchestrate` when it entails code.

## When to use it
- You've made (or are making) a technical/architecture decision and want to record it properly.
- You want to turn a rough idea or a linked issue into a decision record.
- You're about to plan a build with `orchestrate` and need a spec that will clear its quality gate.

**Not for:** general documentation, multi-decision design docs (split those into separate ADRs), or
writing the implementation plan itself — that's `orchestrate`'s job.

## How to invoke

Just ask, in your own words:

> "Write an ADR for switching our session store from in-memory to Redis."
> "Help me spec the decision to add per-tenant rate limiting."
> "Turn issue #412 into an ADR."

## What happens

`adr` runs as an **interactive conductor** — it asks you questions rather than guessing. Roughly:

1. **Discovers your repo's ADR convention** — it looks for an existing ADR folder (`docs/adr/`, `adr/`,
   MADR layouts, …), infers the numbering, status vocabulary, and template style, and finds related
   past decisions. If there's no ADR ledger, it won't create one silently — it confirms the path with
   you first.
2. **Classifies the decision** — `code-change`, `docs-only / no-op`, or `not-ready`. This decides
   whether the orchestrate-oriented sections apply.
3. **Interviews you — only where you're vague.** It won't re-ask what you already stated clearly. It
   draws out the context, the decision, the consequences, and (for a code change) the scope,
   constraints, out-of-scope, and acceptance criteria.
4. **Pushes vague statements to verifiable ones** — "it should be fast" becomes "p95 < 200ms on
   `POST /shares`". Each acceptance criterion gets a **verification mode** (see below).
5. **Grounds lightly in real code** — names the likely affected files/symbols as *anchors* (capped, not
   a plan). Uses CodeGraph if your repo is indexed.
6. **Writes one ADR file** in your repo's convention, and — for a code-change ADR — **self-checks it**
   against the same rubric `orchestrate`'s gate uses, looping back if anything's thin.
7. **Hands off** — for a code-change ADR it offers to run `orchestrate` on the file; for a
   docs-only/no-op ADR it just delivers the record; for `not-ready` it tells you what's still undecided.

## Output

A single, convention-correct ADR file (e.g. `docs/adr/0007-use-redis-sessions.md`) with metadata
(status, related/supersedes) — short, one decision. That file's path is the `spec_path` you hand to
`orchestrate`.

## Verification modes (acceptance criteria)

Every criterion says *how* it will be verified:

| Mode | Verified by |
|---|---|
| `automated-test` | a unit / integration / e2e test |
| `metric/SLO` | a measured number vs a threshold, at a named place |
| `manual-review` | a human check against stated evidence, by a named owner |
| `migration-check` | a data/schema migration verification |
| `policy-signoff` | approval by a named authority |

**For a code-change ADR, at least one criterion must be `automated-test`-shaped** — it seeds
`orchestrate`'s test-first plan. A metric/SLO may complement it but never replace it. If you can't
supply one, `adr` won't hand a testless code-change ADR to `orchestrate`.

## Tips
- Give it whatever you already have (a paragraph, a draft) — it adapts: lots supplied → it critiques and
  fills gaps; little supplied → it interviews.
- Keep it to **one** decision. If you're really deciding several things, let it split them.
- If your repo has no ADR practice yet, it will ask before creating any folder/index.

## Requirements
- **Claude Code** — https://claude.com/claude-code
- The sibling **`orchestrate`** skill (for the shared rubric self-check). Without it, `adr` still writes
  a well-formed ADR but warns it can't guarantee orchestrate-readiness.
- **`python3`** (https://www.python.org) and **`git`** (https://git-scm.com) — for the read-only
  repo/ledger discovery script.
- **CodeGraph** (`codegraph`) — *optional*, https://www.npmjs.com/package/@colbymchenry/codegraph. Used
  for higher-fidelity code grounding when your repo has a `.codegraph/` index; falls back to `grep`/`glob`.
