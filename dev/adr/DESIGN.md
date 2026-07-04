# Design — the `adr` skill

A Claude Code skill (`skills/adr/`) that helps a user author a **well-specified ADR** — one that clears
`orchestrate`'s Phase 0 gate cleanly and gives its derive/fan-out stages what they need. Built from the
GO'd analysis in [`ADR_ANALYSIS.md`](./ADR_ANALYSIS.md); every boundary decision there is load-bearing
here.

> **One line:** interview the user (only where they're vague), ground lightly in the repo + ADR ledger,
> and emit a convention-correct ADR whose acceptance criteria are verifiable — pre-validated against the
> *same, single* rubric `orchestrate`'s gate scores, so the handoff is a formality.

> **Revision r4** — three Codex design-review rounds. r4 re-pins the no-ledger write behaviour (ask
> before creating any ADR path/index; write only the single confirmed file by default). r3's crux: the Phase-0 rubric is now
> authored in **exactly one** place (a JSON block in `spec-quality.md`); the sentinel gate block is
> **generated** from it and both the doc copy and the workflow copy are drift-checked against the
> regenerated output (closing the intra-file table-vs-block split-brain r2 still had); `adr`'s
> forward-looking extras (≥1 automated-test, anchor cap) are separated from the Phase-0 gate and sourced
> from `orchestrate`'s downstream `goap-schema.md`; and CodeGraph is wired into the grounding step.

---

## 1. Shape: a conductor, not a workflow

`orchestrate` fans work out to background agents, so it's a `Workflow` script. The `adr` skill is the
opposite: a **guided authoring conversation**. Its value is elicitation — asking the user the questions
the gate would ask, *before*, interactively. That is inherently **top-level-Claude-driven** (it uses
`AskUserQuestion`, reads the repo, writes one file). So:

- **No `Workflow` script.** The skill is `SKILL.md` (the conductor) + `references/` + one tiny discovery
  helper. No fan-out, no background agents.
- Because the conductor **can read files at runtime**, `adr` consumes the shared rubric *directly* — it
  never carries its own copy of the rubric or the five dimensions (this is what closes the drift risk;
  see §3).

### File layout
```
skills/adr/
  SKILL.md                       # conductor: discovery → intake/classify → interview → draft → self-check → handoff
  references/
    adr-template.md              # Nygard core + code-change sections + metadata (the emitted shape)
    verification-modes.md        # the 5 acceptance-criteria modes + the non-negotiable code-change rule
    reformulation-patterns.md    # GENERIC "weak answer → verifiable answer" patterns (NOT per-rubric-dimension)
  scripts/
    discover-adr-convention.sh   # prints JSON about the repo's ADR ledger/convention (read-only, deterministic)
  tests/
    discover-adr-convention.sh   # checked-in regression guard for the parser (run pre-ship)
```
Note there is **no** rubric/dimension file under `adr/` — the dimensions come from `orchestrate`'s
canonical `spec-quality.md` at runtime (§3). `reformulation-patterns.md` holds only generic
verifiability reformulations (e.g. "'fast' → a latency budget with a mode"), which are not a rubric copy.

---

## 2. Peer dependency on `orchestrate`

The analysis forbids `adr` shipping its own rubric copy, and the canonical rubric lives in the
*enforcer*, `orchestrate`. So `adr` has a **peer dependency** on the `orchestrate` skill being installed
as a sibling (`~/.claude/skills/orchestrate/`), exactly as `orchestrate` peer-depends on `codex-review`.

- **Preflight:** resolve the sibling `orchestrate` skill and read
  `skills/orchestrate/references/spec-quality.md`. If it's missing, warn and fall into degraded mode.
- **Graceful degradation:** if `orchestrate` is absent, `adr` still authors a well-formed ADR (the
  Nygard core is self-contained) but **cannot** run the rubric self-check or promise a code-change
  handoff, and says so. It never falls back to an embedded rubric copy — that would recreate the drift
  the analysis rules out.

---

## 3. Single source of truth for "well-specified" (the coordinated change)

This is the heart of the DRY decision. The subtlety the review surfaced: there are **two distinct
contracts**, and conflating them is the split-brain risk.

- The **Phase-0 rubric** — the handful of dimensions `orchestrate`'s gate actually scores. Their
  labels and pass conditions are defined **only** in `skills/orchestrate/references/spec-quality.md` (this
  design deliberately does not restate them, so it can't drift); `adr` must score these **exactly as
  Phase 0 will**.
- `adr`'s **forward-looking extras** — e.g. "≥1 acceptance criterion is automated-test-shaped for a
  code-change ADR", capped anchors, verification modes. These are **not** Phase-0 gate dimensions —
  `orchestrate` enforces the test requirement *downstream*, in the GOAP node schema's required
  `test_to_write_first` at fan-out (`skills/orchestrate/references/goap-schema.md`), not at Phase 0. So `adr`
  front-loads them as **additional** checks and must say so, rather than smuggling them into "scored
  exactly as Phase 0."

### 3.1 One authored source, everything else generated (`skills/orchestrate/references/spec-quality.md`)
The Phase-0 rubric is authored in **exactly one machine-readable place** — a fenced JSON block in
`spec-quality.md` (deterministic to parse and to generate from), each entry keyed by the shape below.
(This is the schema shape only — the *actual* dimensions live solely in `spec-quality.md`, not here.)
```json
[ { "id": "<dimension-id>",
    "label": "<Human label>",
    "pass_condition": "<what must hold for this dimension to pass>",
    "elicitation_hint": "<the question to ask when this dimension is weak or absent>" } ]
```
Everything else is **derived from this block, never separately authored**:
- The **sentinel gate block** (`<!-- rubric:gate:begin -->…<!-- rubric:gate:end -->`) in
  `spec-quality.md` is **generated** from the JSON (label + pass_condition per dimension) — not
  hand-written.
- `adr` reads the **JSON** at runtime for both elicitation (`elicitation_hint`) and self-check
  (`pass_condition`) — so it scores the identical dimensions the gate does, and holds no copy.
- The forward-looking extras (`≥1 automated-test`, anchor cap, modes) are **not** in this JSON — they
  live in `references/verification-modes.md` and cite `orchestrate`'s downstream `goap-schema.md`
  requirement as their source, clearly labelled "beyond Phase 0, to ensure the fan-out succeeds."

### 3.2 The coordinated file changes (four files)
1. **New:** `skills/orchestrate/references/spec-quality.md` — the authored JSON rubric + generated gate block.
2. `skills/orchestrate/scripts/orchestrate.workflow.js` — the gate prompt embeds the **generated gate block**
   verbatim between the same sentinels as a marked region (workflow scripts have no runtime FS access,
   so the block must be embedded, but it is generated, not authored).
3. `skills/orchestrate/references/goap-schema.md` — replace its restated rubric line with a link to
   `spec-quality.md`.
4. `skills/orchestrate/SKILL.md` — add `references/spec-quality.md` to its reference-file list.

### 3.3 Drift guard — regenerate and compare (`dev/orchestrate/tests/rubric-drift.sh`)
The test **regenerates the gate block from the authored JSON** and asserts (normalized) that **both**
(a) the checked-in sentinel block in `spec-quality.md` and (b) the sentinel region embedded in
`orchestrate.workflow.js` are byte-identical to the freshly generated output. So the JSON is the only
thing anyone edits; the block-in-doc and the block-in-workflow are both provably generated from it, and
any hand-edit to either fails the test. This closes the intra-file split-brain (table vs. gate block)
*and* the doc-vs-workflow split-brain in one guard. **Wiring:** documented + run as a pre-ship gate,
`bash skills/orchestrate/tests/rubric-drift.sh`, before either skill ships (not merely advisory).

Because `adr` reads the JSON at runtime and the gate block is generated from that same JSON, there is
**no** authored rubric copy anywhere but the JSON — the B1 "unguarded local derivative" is eliminated by
construction.

---

## 4. The conductor flow (SKILL.md)

Six foreground phases, human in the loop.

### Phase 0 — Discovery (read-only, before any questions)
Run `scripts/discover-adr-convention.sh` (+ `.codegraph/` detection). It prints JSON:
```jsonc
{ "adr_dir": "...", "index_file": "... | null", "next_number": "0007", "number_format": "%04d",
  "status_vocab": ["proposed","accepted","superseded"], "template_style": "nygard | madr | custom | none",
  "has_codegraph": true,
  "existing_adrs": [ { "path":"...", "number":"0006", "title":"...", "status":"accepted",
                      "date":"2026-05-01", "supersedes":"0003 | null", "superseded_by":"0009 | null",
                      "related":["0004"], "summary_excerpt":"first heading + first sentence" } ] }
```
Discovered values **override** defaults; defaults (`docs/adr/NNN-<slug>.md`, `status: proposed`) apply
**only** when nothing is found. The skill never rejects an ADR for deviating from a *default*.
The `existing_adrs[]` item schema is fixed (above) so overlap detection is reliable without dumping full
ADR bodies; the conductor reads the **full text of the likely-overlap candidates only** before asking
new/amends/supersedes (W: overlap contract).

### Phase 1 — Intake & classify
- **Read what the user supplied** (a sentence, paragraph, rough draft, linked issue). Adaptive mode:
  lots supplied → *critique-and-fill*; little supplied → *interview*.
- **Ledger check (ADR-as-DRY):** search `existing_adrs` for overlap; read the full text of candidates;
  ask whether this is **new / amends / supersedes** → sets `Related ADRs` / `Supersedes` metadata.
- **No-ledger / no-convention branch (pinned default — a write decision, not tuning).** When Phase 0
  found no ADR ledger or convention, the skill **must not silently create one**. It **confirms the ADR
  path with the user** first, and by default writes **only the single ADR file** at that confirmed path.
  It scaffolds an index / ledger directory **only after explicit user confirmation** — never as a side
  effect of drafting one ADR.
- **Handoff classification:** `code-change` | `docs-only/no-op` | `not-ready` — gates §4.5.

### Phase 2 — Elicitation (only for weak/missing dimensions)
Read the **rubric JSON** from `spec-quality.md`; for each Phase-0 dimension that is weak/absent, ask its
`elicitation_hint` question — but never interrogate what the user already stated clearly. Always elicit
the invariant ADR core (Context · Decision · Consequences).
- **Push vague → verifiable** using `references/reformulation-patterns.md`. Each acceptance criterion
  gets a **verification mode** (`automated-test | metric/SLO | manual-review | migration-check |
  policy-signoff`). **Forward-looking extra (not a Phase-0 dimension — see §3):** for a `code-change`
  ADR, **≥1 `automated-test`-shaped criterion is required and non-negotiable** (it front-loads
  `orchestrate`'s downstream `test_to_write_first`). If the user supplies none, the skill *proposes* one
  for confirmation; if the user rejects it and none is possible, the ADR is **reclassified `not-ready`**
  or delivered **without a code-change handoff** (user's choice) — it never hands a testless code-change
  ADR to `orchestrate`.
- **Thin grounding — use the highest-fidelity source available.** When `discovery.has_codegraph` is
  true, use **`codegraph explore` / the CodeGraph MCP first** to identify the anchor set (symbols +
  call paths); fall back to `rg`/glob/read only when there is no `.codegraph/` or CodeGraph fails. Name
  **likely affected files/symbols + current constraints as anchors** — a capped set (**≤ 7**; over the
  cap, keep the highest-signal and note the elision). Never emit ordered steps or a lane decomposition —
  that is `orchestrate`'s job.

### Phase 3 — Draft
Emit the ADR from `references/adr-template.md` in the **discovered** convention (path, number, status),
with the ledger metadata. Keep it an ADR — **one decision, short**. If the user is actually making
several decisions, split into separate ADRs. Write to the path resolved in Phase 1 — the discovered
convention's path, or, when no convention existed, the path the user confirmed (never a silently-created
default). That path is the future `spec_path`.

### Phase 4 — Self-check (code-change only; requires `orchestrate` present)
Read `spec-quality.md`'s **rubric JSON** and score the draft against each Phase-0 `pass_condition`
exactly as `orchestrate`'s Phase 0 will (same source, so no drift). Separately confirm the
forward-looking extras from §3 (≥1 automated-test-shaped criterion, anchors present) — labelled as
*beyond Phase 0*, not folded into the gate score. Surface any residual gap and loop to Phase 2 rather
than shipping a spec that would bounce. Phase 0 remains authoritative — this is a courtesy pre-check.

### Phase 5 — Handoff
- **`code-change`:** hand off to the **`orchestrate` *skill/conductor*** (not the workflow directly) —
  give it the ADR text + `spec_path` and let *it* run its own Phase 0 provenance binding (repo/branch/
  commit/dirty snapshot) before invoking its workflow. Calling `orchestrate.workflow.js` directly would
  skip that provenance and strip the plan's audit anchor (W: handoff/provenance). Invoking is the user's
  call (`orchestrate` is an opt-in multi-agent run).
- **`docs-only/no-op`:** deliver the ADR; **do not offer an `orchestrate` handoff.** Do *not* claim it
  "would no-op" — `orchestrate` runs its spec-quality gate *before* the derive step that can return
  `route:"noop"`, so a non-code ADR (correctly lacking implementation criteria) would be **blocked by
  the gate before ever reaching the no-op route**. The honest contract: non-code ADRs are authored as
  ADRs and simply not handed off (W: no-op gate order).
- **`not-ready`:** deliver what exists and surface the specific undecided points, rather than
  manufacturing a false spec.

---

## 5. `SKILL.md` frontmatter (draft)

```yaml
---
name: adr
description: >
  Help the user author a well-specified Architecture Decision Record (ADR) — a single, well-scoped
  decision with context, consequences, and verifiable acceptance criteria. Use when the user wants to
  write / draft / scope an ADR, record an architecture or technical decision, turn a rough idea or issue
  into a decision record, or prepare a spec to feed the `orchestrate` planning skill. Discovers the
  repo's existing ADR convention and ledger, interviews only where the request is vague, grounds lightly
  in real code, and pre-validates the result against the same rubric `orchestrate`'s Phase 0 gate scores
  — so a code-change ADR hands off cleanly. Not for general documentation, multi-decision design docs,
  or writing the implementation plan itself (that is `orchestrate`'s job).
---
```

---

## 6. Key artifacts (contents in brief)

- **`references/adr-template.md`** — Status · Context · Decision · Consequences (invariant core), then
  for code-change ADRs: **Scope**, **Out-of-scope**, **Constraints** (may cite an implementation
  principle, incl. a SOLID one, when code-structural), **Acceptance criteria** (each with a verification
  mode; ≥1 automated-test-shaped), **Affected-code anchors** (≤7), **Related ADRs / Supersedes**.
- **`references/verification-modes.md`** — the five modes, the non-negotiable code-change rule, and the
  "observable evidence + owner" requirement for qualitative criteria. Cites `orchestrate`'s downstream
  `goap-schema.md` `test_to_write_first` requirement as the source of the automated-test rule — these
  are *forward-looking extras beyond Phase 0*, not the Phase-0 rubric (§3).
- **`references/reformulation-patterns.md`** — generic weak→verifiable rewrites only; **no** rubric
  dimensions (those are read from `spec-quality.md`'s JSON).
- **`scripts/discover-adr-convention.sh`** — read-only detection; prints the Phase 0 JSON (with the
  fixed `existing_adrs[]` item schema).
- **`tests/discover-adr-convention.sh`** — checked-in regression guard for the parser (both supersession
  directions, `Related ADRs:`, prose-vs-metadata excerpts, numbering, CodeGraph root scoping). Pre-ship
  validation: `bash skills/adr/tests/discover-adr-convention.sh`.
- **(sibling) `skills/orchestrate/references/spec-quality.md`** — the one authored JSON rubric + a *generated*
  sentinel gate block (§3.1).
- **(sibling) `dev/orchestrate/tests/rubric-drift.sh`** — regenerates the gate block from the JSON and
  asserts the doc block and the workflow region both match it (§3.3).

---

## 7. Anti-goals (explicit guards)

- **Not a design doc.** One decision per ADR, short; split multi-decision requests.
- **Not a planner.** Anchors only — no ordered steps, no lane decomposition.
- **Not a rubric fork.** `adr` reads the canonical dimensions; it embeds none.
- **Not a form.** Friction only where the user was vague.
- **Not silent on non-code decisions.** A policy/no-op ADR is authored properly and *not* handed off.

---

## 8. Open (genuine tuning only)

With the review's fixes, the write-and-handoff-affecting choices are now pinned in §4. What remains is
soft tuning: the exact interview-vs-critique switch threshold, and the wording/aggressiveness of the
elicitation prompts — both safe to settle during build and adjust from use.
