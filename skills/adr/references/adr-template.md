# ADR template

The shape the skill emits. **Conform to the repo's discovered template first** (Phase 0); use this only
as the fallback when the repo has no convention. The **core** (Status · Context · Decision ·
Consequences, one decision) is invariant and always present. The **code-change sections** are added only
for a `code-change` ADR — a docs-only/no-op ADR omits them.

Front-matter/number/status must match the repo's discovered `number_format` and `status_vocab`; the
values below are the no-convention defaults.

```markdown
# <NNNN>. <Short decision title>

- Status: proposed            <!-- or the repo's status vocabulary; supersede rather than edit -->
- Date: <YYYY-MM-DD>
- Related ADRs: <NNNN, …>     <!-- omit if none -->
- Supersedes: <NNNN>          <!-- omit if none -->

## Context

<The forces at play: the problem, the goal, and why now. State it so a reader who wasn't in the room
understands what pressure forced a decision.>

## Decision

<The single decision, stated plainly and actively: "We will …". One decision per ADR — if there are
several, split into separate ADRs.>

## Consequences

<What becomes true, easier, and harder as a result — including the costs and the risks accepted. Honest
trade-offs, not just benefits.>

<!-- ── the sections below are for a CODE-CHANGE ADR only ── -->

<!-- The section↔rubric-dimension mapping and each dimension's pass condition are defined in
     orchestrate/references/spec-quality.md and loaded at runtime — not restated here. -->

## Scope

<List the concrete parts this change includes, and where it stops.>

## Out of scope

<List what is deliberately excluded from this decision.>

## Constraints

<List the hard constraints and non-negotiables the solution must respect: compatibility,
performance/SLO, security, deadlines, mandated tech. May cite an implementation principle (e.g. a
specific SOLID principle, or DRY) when the decision is code-structural.>

## Acceptance criteria

<How you will verify the change is done and correct. Each criterion is verifiable and carries its
verification mode. For a code-change ADR, at least one MUST be automated-test-shaped (it seeds
orchestrate's test-first plan); a metric/SLO or qualitative criterion may complement but never replace
it, and a qualitative criterion names observable evidence + an owner. See references/verification-modes.md.>

- [ ] <criterion> — mode: `automated-test` — <the test target/assertion, e.g. `POST /shares → 201 + id; 403 without perm`>
- [ ] <criterion> — mode: `metric/SLO` — <the metric + threshold + where measured>
- [ ] <criterion> — mode: `manual-review | migration-check | policy-signoff` — <evidence + owner>

## Affected-code anchors

<Grounding anchors only — NOT an implementation plan (no ordered steps, no workstream/lane decomposition;
that is orchestrate's job). ≤ 7 of the highest-signal files/symbols this decision touches, with a note.>

- `path/to/file.ext` :: `Symbol` — <why it's relevant / the current constraint here>
```
