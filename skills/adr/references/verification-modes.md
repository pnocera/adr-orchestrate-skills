# Verification modes for acceptance criteria

Every acceptance criterion in a code-change ADR must be **verifiable** and labelled with **how** it will
be verified. This keeps test-first pressure where it belongs without forcing genuinely qualitative
decisions into test syntax.

> **Source note.** These modes — and especially the automated-test rule below — are **not** part of the
> Phase-0 spec-quality rubric (`../../orchestrate/references/spec-quality.md` is the sole definition of
> that; don't restate it here). They are a **forward-looking extra** the `adr` skill front-loads because
> `orchestrate` requires every fan-out GOAP node to carry a `test_to_write_first` of kind
> `unit`/`integration`/`e2e` — see `../../orchestrate/references/goap-schema.md`. Cite that file, not the
> rubric, as their source.

## The five modes

| Mode | Verified by | Good for |
|---|---|---|
| `automated-test` | a unit / integration / e2e test that fails before, passes after | behaviour, contracts, regressions |
| `metric/SLO` | a measured number vs a threshold, at a named place | performance, reliability, capacity |
| `manual-review` | a human check against stated evidence, by a named owner | UX, docs quality, judgement calls |
| `migration-check` | a data/schema migration verification (dry-run, row counts, reversibility) | data & schema changes |
| `policy-signoff` | an approval by a named authority against a policy | security, compliance, governance |

## The non-negotiable rule for a code-change ADR

- **At least one acceptance criterion MUST be `automated-test`-shaped** — concrete enough to seed a
  failing test (a target + an assertion). This is what makes the `orchestrate` handoff reliable.
- A `metric/SLO` or qualitative criterion **may complement but never replace** the automated-test one.
- If the user offers only non-test criteria, the skill **proposes** an automated-test-shaped criterion
  for confirmation. If the user rejects it and none is genuinely possible, the ADR is **reclassified
  `not-ready`** or delivered **without a code-change handoff** — a testless code-change ADR is never
  handed to `orchestrate`.

## Making a criterion verifiable

- **Every** criterion states its mode.
- A **qualitative** criterion (`manual-review` / `policy-signoff`) must name the **observable evidence**
  ("screenshots of the empty/error/loaded states", "the threat-model doc section X") and an **owner**
  (who signs off) — otherwise it isn't verifiable, it's a wish.
- An `automated-test` criterion names a **target** and an **assertion**, not "add tests".
- A `metric/SLO` criterion names the **metric, the threshold, and where it's measured**
  ("p95 latency < 200ms on `POST /shares`, from the API dashboard").

See `reformulation-patterns.md` for turning vague statements into these shapes.
