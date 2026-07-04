# Spec-quality rubric — the single source of truth

This file is the **one authored definition** of what "well-specified" means for a change request that
`orchestrate` will plan from. Both skills consume it:

- **`orchestrate`'s Phase 0 gate** scores a spec against these five dimensions. Because its workflow
  script has no filesystem access at runtime, it embeds a *generated* copy of the gate block below (see
  the marked region in `scripts/orchestrate.workflow.js`).
- **The `adr` skill** reads the JSON block below directly (at authoring time) to drive its elicitation
  and its exit self-check — so it scores the *same* dimensions the gate does, and holds no copy.

**Do not hand-edit the gate block.** Edit only the JSON. The gate block is generated from it, and
`dev/orchestrate/tests/rubric-drift.sh` fails if the gate block here — or the embedded region in the workflow — differs
from what the JSON regenerates. This is the guard that keeps the two consumers from drifting.

> Scope note: these five are the **Phase-0 gate** dimensions only. `orchestrate`'s *downstream*
> requirements (e.g. every GOAP node carrying a `test_to_write_first`, see `goap-schema.md`) are **not**
> part of this rubric — they are enforced later, at fan-out. Skills that front-load them (the `adr`
> skill's "≥1 automated-test-shaped criterion for a code-change ADR") must cite `goap-schema.md`, not
> this file.

## Authored source (the only thing to edit)

```json
[
  { "id": "goal-clear",
    "label": "Goal clear",
    "pass_condition": "the goal or problem being solved is stated unambiguously",
    "elicitation_hint": "In one or two sentences, what problem does this solve, and why now?" },
  { "id": "acceptance-criteria",
    "label": "Acceptance criteria present",
    "pass_condition": "at least one verifiable acceptance criterion is stated",
    "elicitation_hint": "How will we know it is done and correct — what would you check, or a test assert?" },
  { "id": "scope-bounded",
    "label": "Scope bounded",
    "pass_condition": "what is included is explicit and finite",
    "elicitation_hint": "What exactly is included in this change, and where does it stop?" },
  { "id": "constraints-stated",
    "label": "Constraints stated",
    "pass_condition": "hard constraints and non-negotiables are listed",
    "elicitation_hint": "What must the solution respect — compatibility, performance, security, deadlines, mandated tech?" },
  { "id": "out-of-scope-stated",
    "label": "Out-of-scope stated",
    "pass_condition": "what is explicitly not included is listed",
    "elicitation_hint": "What related things are explicitly NOT part of this decision?" }
]
```

## Generated gate block (do not edit — run `dev/orchestrate/tests/rubric-drift.sh`)

<!-- rubric:gate:begin -->
- Goal clear: the goal or problem being solved is stated unambiguously
- Acceptance criteria present: at least one verifiable acceptance criterion is stated
- Scope bounded: what is included is explicit and finite
- Constraints stated: hard constraints and non-negotiables are listed
- Out-of-scope stated: what is explicitly not included is listed
<!-- rubric:gate:end -->
