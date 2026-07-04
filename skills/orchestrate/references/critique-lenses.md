# Critique lenses (the Codex panel)

The panel replaces a single completeness critic with **N independent Codex reviewers, each a
distinct lens**, run concurrently. Codex is a *different model* than the synthesizer — that is the
entire point: an adversary shares no blind spots with the author. Per the `codex-review` skill,
**keep each lens's instructions minimal** — name what the artifact is and the lens, point at the
plan + evidence, and let Codex discover the gaps. Do not hand it a checklist of what to confirm.

Each lens gets its own instructions file (unique name, in the project):
`reviews/<run>-<lens>-r<round>-codex-instructions.md`, and its own review file
`…-codex-review.md`. Every lens ends its review with exactly `VERDICT: GO` or
`VERDICT: FIXES_REQUIRED`. Launch them **concurrently in the background**; wait for `^DONE` in each
pane before reading (see SKILL.md "Completion signal").

## The lenses

| Lens | What it hunts (kept deliberately open-ended) | When |
|---|---|---|
| **correctness** | missing dependencies, uncovered risks, edge cases, wrong action semantics, an action whose effects don't actually follow from it | always |
| **integration** | cross-workstream gaps, contract mismatches at the seams, ordering hazards, an effect one lane assumes but no lane produces | always (skip only on a 1-lane run, or a **lightweight** run) |
| **test-coverage** | test completeness **and false-green holes** — a `test_to_write_first` that would still pass if the behaviour regressed (too-narrow snapshot, fixture that masks the bug, substring assert). **This lens owns the false-green request** — write it into this lens's instructions, because `codex_session.sh` does not inject it. | always |
| **provenance** | audit each node's `evidence` / `requires_existing_facts` against cited source — does `src/api/router.rs:L44` actually contain the symbol claimed? Kills confident-but-false citations. | **mandatory & tiered** (below) |

### Provenance tiering (cost control without skipping)

The provenance lens is **never fully skipped — not even on a lightweight run** (a lightweight run
drops *integration*, never provenance). It always audits:
- **every `risk:"high"` node**, and
- **every citation on a dirty-worktree run** — recompute each `evidence.content_hash`
  (`sha256:<hex>` of the cited lines in the working tree) and the run `patch_hash` and compare to the
  current worktree first; on mismatch, abort the round and re-snapshot,

plus a **bounded sample** of `low`/`med` nodes. Every citation it *skips* is recorded with the
reason — silent truncation reads as "audited everything" when it wasn't.

## Minimal instructions template (per lens)

```markdown
# Review request — <lens> lens

Review the synthesized execution plan at `<path to the plan artifact>` through the **<lens>** lens
only. It is a dependency-ordered, test-first GOAP plan produced from `<spec>`; each node carries
evidence pointers into the repo at commit `<commit>`( + dirty patch `<patch>` ).

Discover the <lens> weaknesses yourself — do not confine yourself to a checklist. Verify claims
against the real source at that revision, not the plan's prose.
<test-coverage lens only:> Audit each `test_to_write_first` for false-green holes — a test that would
still pass if the behaviour it guards regressed.
<provenance lens only:> Verify each cited evidence pointer actually contains what the node claims,
at the bound revision; list any citation that does not resolve.

Every finding (BLOCKER / WARN / NIT) needs a concrete recommended fix. End with a final line that is
exactly `VERDICT: GO` or `VERDICT: FIXES_REQUIRED`.
```

For a **re-review** (round ≥ 1), do NOT restate findings. Point the lens at **its own prior review
file** + the (re-synthesized) plan, say the findings were addressed, and let it re-verify.

## Optional: structured-findings contract (unattended low-risk auto-exit only)

By **default the primary loop requires only the `VERDICT:` line** — nothing more. Enable this block
**only** when the user wants the loop to ship on low-risk residue without a human. Then each lens
additionally appends a machine-readable block the conductor parses:

```jsonc
// FINDINGS-JSON
[ { "lens": "correctness", "severity": "NIT", "risk": "low", "blocking": false,
    "node_id": "api.create-share-endpoint", "status": "open", "summary": "…" } ]
```

The conductor may ship when every remaining finding is `severity:"NIT"` / `risk:"low"`. This trades
the minimal-instructions discipline for a parseable contract — hence opt-in, off by default.
