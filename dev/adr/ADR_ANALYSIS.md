# Analysis — the `adr` skill

A design analysis for a Claude Code skill (`skills/adr/`) that helps a user author a **well-specified
ADR** to feed the `orchestrate` skill. Written to be reviewed (by Codex) before we design/build.

> **Revision r4** — incorporates three Codex review rounds (r1→r3, all FIXES_REQUIRED). Boundary
> decisions the reviews demanded (handoff suitability, a *concretely chosen* rubric authority + drift
> check, ledger + convention discovery, grounding limits, verifiability modes) are resolved in-text;
> the ADR-core-vs-convention rejection rule is corrected; and the ≥1 automated-test-shaped criterion
> for code-change ADRs is fixed as non-negotiable (not replaceable by a metric/SLO).

---

## 1. What problem this actually solves

`orchestrate` turns a change request into a dependency-ordered, test-first plan — but its own analysis
(`../orchestrate/ANALYSIS.md`) names the load-bearing precondition bluntly:

> *"'Survived veto + re-review' is doing a lot of quiet work … Garbage ADR → confidently-structured
> garbage plan."*

`orchestrate` guards against this **reactively**: Phase 0 scores the spec against a rubric and
**blocks** if it's under-specified, handing back `gaps` for a human to fix. That's a gate, not a
guide — it tells you the ADR is bad, not how to make it good, and it fires *after* you've decided to
run the pipeline.

**The `adr` skill is the proactive upstream partner of that gate.** Its job is to *produce* an ADR
that is **expected to pass Phase 0 cleanly** and gives the derive/fan-out stages the concreteness they
need. Phase 0 **remains the authoritative contract** — the `adr` skill's own self-check is a courtesy
that reduces round-trips, not a replacement for the gate. In one line: *front-load the
well-specification so Phase 0 passes on the first try.*

This is the single highest-leverage place to add quality to the whole `orchestrate` flow, because
everything downstream inherits the input's authority.

---

## 2. "Well-specified" has two masters — and not every ADR is a code change

An ADR here is not just *a good ADR in the abstract*; it is *a good ADR that `orchestrate` can plan
from* — **when a plan is even warranted.**

### (A) The ADR itself — separate the invariant core from repo convention
- **ADR core (invariant, Nygard):** a **single decision**, with **Status · Context · Decision ·
  Consequences**, immutable + superseded rather than edited, one decision per record. The skill must
  **require and elicit** these — an ADR missing them is not well-formed, so the skill draws them out
  rather than accepting their absence.
- **Repo convention (variable, discovered — never hard-coded):** numbering scheme, dating, file path
  (`docs/adr/` vs `adr/` vs MADR vs a custom template), status vocabulary (`proposed` vs `accepted`
  at creation), and whether an index exists. The skill **discovers and conforms to** these, and only
  falls back to a default (`docs/adr/NNN-<slug>.md`, `status: proposed`) when the repo has no
  convention. The skill must **never reject an ADR for deviating from a default convention** — the
  "never reject" rule applies to *convention*, not to the invariant core above. Treating convention as
  invariant would fight real repositories.

### (B) `orchestrate`'s input contract (verified against source) — *for code-changing ADRs*
- **Phase 0 rubric** (`orchestrate` scores exactly this): the well-specified dimensions defined in
  `skills/orchestrate/references/spec-quality.md` — the single source of truth (not restated here, so it can't
  drift; inspect that file for the current dimensions).
- **Derive/fan-out needs:** enough concreteness that "Understand" can **derive workstreams** and name
  **concrete seeds**. The skill supplies *anchors*, not lanes (see §4 grounding contract).
- **Test-first pressure:** each GOAP node writes a failing test first, so acceptance criteria must be
  **verifiable** — but not necessarily a unit test (see §4 verifiability modes).
- **Consumption shape:** `orchestrate` is invoked with `spec` (full text) + `spec_path`; the skill's
  deliverable is a durable ADR **file** whose path *is* the `spec_path`.

### (C) Handoff suitability — the classification that gates (B)
`orchestrate` itself supports a `route:"noop"` outcome (docs-only / no code change), and plenty of
valid ADRs record a **policy, process, or pure-architecture** decision with no immediate
implementation. So the skill must **classify the ADR before promising an `orchestrate` handoff**:
- **`code-change`** → apply contract (B) in full; the ADR file's path becomes `spec_path`; hand off.
- **`docs-only / no-op`** → still author a proper ADR (A), but **offer no `orchestrate` handoff** (do
  not claim it "would no-op" — `orchestrate`'s gate runs before its no-op route, so a non-code ADR would
  be blocked by the gate first; see the design); do **not** force implementation-style criteria onto it.
- **`not-ready`** → the decision itself is unsettled; the skill surfaces what's undecided rather than
  manufacturing a false spec.

Without this classification the skill would over-specify implementation criteria for non-implementation
decisions, or invite `orchestrate` runs that can only no-op.

---

## 3. Where the skill's value concentrates

The value is **not** the template — a blank ADR template is a five-minute web search. The value is
**elicitation**: most under-specification is a blind spot invisible to the author, so the skill should
**interview** to surface exactly the fields the rubric checks, in the user's domain terms, and refuse
to stop while a required dimension is empty or hand-wavy. Concretely it earns its keep by:

1. **Asking the questions Phase 0 would ask** — but *before*, interactively, so the answer becomes the
   ADR rather than a rejection reason.
2. **Pushing vague acceptance criteria to verifiable ones** — "it should be fast" → "p95 < 200ms on
   `POST /shares`" — because that is what becomes a test or an SLO check.
3. **Grounding lightly in real code and in the existing ADR ledger** (see §4) — enough to ask concrete
   questions and to link/supersede correctly, no more.
4. **Self-checking against `orchestrate`'s own rubric** before handoff (single source of truth — §5).

---

## 4. Proposed shape (boundaries resolved)

- **`SKILL.md` (conductor).** An elicitation flow that: (a) **discovers repo ADR convention + ledger**
  first; (b) does **thin code grounding**; (c) **classifies handoff suitability** (§2C); (d) interviews
  only for the missing/weak required dimensions (don't interrogate what's already clear); (e) emits the
  ADR file in the repo's convention; (f) runs the shared rubric self-check for `code-change` ADRs.
- **Template** (`references/adr-template.md`): the ADR core (A) + the orchestrate-required sections for
  code-change ADRs (Scope / Out-of-scope / Constraints / **Acceptance criteria with verification
  mode** / **Affected-code anchors** / **Related ADRs · Supersedes**).
- **Rubric authority — decided (not a menu).** "Well-specified" is defined in exactly **one** place and
  everything else refers to it:
  - **Canonical source:** extract the five-dimension Phase 0 rubric into a single file
    `skills/orchestrate/references/spec-quality.md` (the enforcer owns the definition).
  - `orchestrate`'s `goap-schema.md` **stops restating** the rubric and links to that file.
  - `orchestrate`'s workflow gate prompt necessarily keeps an **embedded copy** (workflow scripts have
    no filesystem access at runtime, so the prompt string can't read the file). That copy is kept
    honest by a **concrete drift check**: a test that reads `spec-quality.md` and asserts the rubric
    substring appears verbatim in the workflow gate prompt — it fails if either side is edited without
    the other.
  - The `adr` skill (conductor-driven Claude, which *can* read files) **reads the same
    `spec-quality.md`** for both its elicitation and its exit self-check, and **ships no rubric copy of
    its own**. One definition; two consumers; one automated guard against divergence.

### Mandatory pre-draft discovery (both cheap, both prevent silent errors)
- **ADR-ledger discovery** (enforces the ADR-as-DRY rule of §5): locate the repo's ADR directory /
  index, search for related/overlapping decisions, and ask whether this ADR is **new / amends /
  supersedes** — emitting `Related ADRs` / `Supersedes` metadata. If no ledger exists, the skill **must
  not silently create one**: it confirms the ADR path with the user, writes only that single file by
  default, and scaffolds an index/ledger **only after explicit confirmation** (pinned in the design).
  Without this the skill can't know to link vs. duplicate.
- **Convention discovery** (from §2A): infer path, numbering (next number from existing files), status
  vocabulary, and template style from what's already in the repo; fall back to the default only when
  none exists.

### Thin grounding contract (anchors, not a plan)
`orchestrate` owns code-grounded workstream derivation and requires each lane to have seeds, so the
`adr` skill must **not** pre-plan lanes. It may only: detect `.codegraph/` (use it, else Grep/Glob);
identify **likely affected files/symbols and current constraints as anchors** (a small, **capped**
set); and read existing ADR conventions. It must **never** emit ordered implementation steps or a
lane decomposition — that is `orchestrate`'s job, and duplicating it here re-introduces drift.

### Acceptance criteria — verifiable, with a labelled mode (not "unit test or bust")
Every criterion must be **verifiable** and carry its **verification mode**: `automated-test` |
`metric/SLO` | `manual-review` | `migration-check` | `policy-signoff`. For a `code-change` ADR,
**at least one** criterion must be `automated-test`-shaped so it can seed a `test_to_write_first`
(this is **non-negotiable** — every `orchestrate` fan-out node carries a required `test_to_write_first`
of kind `unit`/`integration`/`e2e`, so a code-change ADR with no test-shaped criterion cannot produce
a reliable plan). A `metric/SLO` or qualitative/governance criterion **may complement but never
replace** that required test-shaped one, and must name **observable evidence and an owner**. This
keeps test-first pressure where it belongs without distorting genuinely qualitative decisions.

---

## 5. On DRY and SOLID (the explicit question) — and the one hard decision it forces

**SOLID: skip it as a skill principle.** SOLID is an object-oriented *code-structure* discipline;
bolting it onto ADR *authoring* is ceremony. The only honest connection: when the decision is itself
code-structural, the ADR's **Constraints** may *cite* a specific principle (incl. a SOLID one) as an
implementation constraint. That's the ADR imposing a constraint, not the skill being organized by it.

**DRY: invoke it, but only as two operational rules — and one is a design gate, not a nicety:**
1. **ADR-as-DRY (document discipline):** one decision per record; don't restate what another ADR
   decides — **link/supersede** instead. This is enforced by the ledger discovery in §4, not by
   exhortation.
2. **Single source of truth for "well-specified" — a HARD design decision (must be made before
   building).** The rubric `adr` drives toward and the rubric `orchestrate`'s Phase 0 scores against
   **must be one definition**. §4 resolves this concretely: `skills/orchestrate/references/spec-quality.md`
   is the single canonical rubric, the workflow's embedded copy is guarded by a drift-check test, and
   `adr` reads the canonical file rather than copying it. This is the DRY point that, left implicit,
   would have Section 4 recreate the very drift Section 5 warns about (the review caught exactly this
   contradiction in r1).

So: **mention DRY** as these two rules, one of which is a build-blocking decision; **skip SOLID** as a
meta-principle, permitting it only as an optional cited implementation constraint.

---

## 6. Open questions that genuinely remain (for the reviewer)

The r1/r2 reviews turned the load-bearing questions (including rubric authority, now decided in §4/§5.2)
into the decisions above. What's left is genuinely tuning, safe to settle during design:

1. **Interview vs. template-fill default.** Interactive interview (higher quality, more friction) vs.
   fill-and-critique — and should the skill adapt to how much the user pre-supplied?
2. **Anchor cap.** What's the right cap on affected-code anchors before it stops being "grounding" and
   starts being "planning"?
3. **Verification-mode elicitation (tuning only — the §4 rule is non-negotiable).** The requirement of
   ≥1 `automated-test`-shaped criterion for a `code-change` ADR is fixed; what's open is *how* the skill
   elicits/escalates when a user initially offers only `metric/SLO` or qualitative criteria (prompt for
   a test-shaped one, propose one for confirmation, or block the code-change handoff until supplied).
