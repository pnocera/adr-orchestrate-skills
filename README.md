# Orchestration skills

Three Claude Code skills for turning a decision into carefully-planned software:

- **`adr`** — interviews you to author a **well-specified ADR** (Architecture Decision Record): a
  single, well-scoped decision with context, consequences, and *verifiable* acceptance criteria.
- **`orchestrate`** — turns a well-specified change request into a **dependency-ordered, test-first,
  code-grounded execution plan**, via a dynamically-derived fan-out of analysis agents, a synthesis
  barrier that reconciles conflicts, and a perspective-diverse **Codex critique panel** — before a
  human ratifies and writes the plan of record.
- **`codex-review`** — gets an independent second opinion from **Codex** (a different model) on any
  artifact, or asks Codex a question. It's what `orchestrate`'s critique panel runs on, and is useful
  standalone.

They're designed to be used together — `adr` produces the input `orchestrate` plans from, and
`orchestrate`'s panel runs on `codex-review`:

```
your decision ──▶ [ adr ] ──▶ a well-specified ADR ──▶ [ orchestrate ] ──▶ a dependency-ordered,
                                    (spec_path)          └── critique panel ──┐   test-first plan
                                                              runs on          │   (you ratify it)
                                                          [ codex-review ] ◀───┘
```

A single, drift-tested "well-specified" rubric couples `adr` and `orchestrate`, so the ADR that `adr`
blesses is exactly the ADR `orchestrate` accepts.

## Documentation

Full how-to guides live in **[`docs/`](./docs/README.md)**:

- [Getting oriented](./docs/README.md) — which skill to reach for, and the pipeline.
- [Using `adr`](./docs/adr.md)
- [Using `orchestrate`](./docs/orchestrate.md)
- [Using `codex-review`](./docs/codex-review.md)
- [End-to-end walkthrough](./docs/end-to-end.md) — from a rough idea to a build plan.

## Repository layout

```
orchestration/
├── docs/                         # how-to documentation (start at docs/README.md)
├── skills/                       # shippable runtime — deploy THESE
│   ├── orchestrate/              # SKILL.md, references/, scripts/
│   ├── adr/                      # SKILL.md, references/, scripts/
│   └── codex-review/             # bundled peer skill — drives Codex in WezTerm
└── dev/                          # development artifacts, one folder per skill (NOT shipped)
    ├── orchestrate/              # ANALYSIS.md, DESIGN.md, orchestration.jpeg, reviews/, tests/
    ├── adr/                      # ADR_ANALYSIS.md, DESIGN.md, reviews/, tests/
    └── codex-review/             # reviews/ + qa/ from the codex-review helper work
```

`skills/` is the deployable unit; `dev/` holds the analysis, design docs, review trails, and test
harnesses used to build and maintain the skills.

## Install

Copy the three skill folders to `~/.claude/skills/` as **siblings** (each resolves the others by
sibling path):

```bash
cp -r skills/orchestrate  ~/.claude/skills/orchestrate
cp -r skills/adr          ~/.claude/skills/adr
cp -r skills/codex-review ~/.claude/skills/codex-review   # skip if already installed globally
```

Claude Code discovers them automatically; invoke by intent ("write an ADR for…", "plan this ADR…",
"have Codex review this") or by name.

## Requirements

| Tool | Needed for | Reference |
|---|---|---|
| **Claude Code** | running all three skills (`orchestrate` uses its **Workflow** tool) | https://claude.com/claude-code |
| **Codex** CLI (`codex`) | `codex-review`, and `orchestrate`'s critique panel | https://github.com/openai/codex |
| **WezTerm** (`wezterm`) | the GUI terminal the Codex sessions run in | https://wezterm.org |
| **CodeGraph** (`codegraph`) — *optional* | higher-fidelity code grounding for `adr`/`orchestrate`; both fall back to `grep`/`glob` when absent | https://www.npmjs.com/package/@colbymchenry/codegraph |

Also needed by `adr`'s read-only discovery script: **`python3`** (https://www.python.org) and **`git`**
(https://git-scm.com). See [`docs/`](./docs/README.md) for per-skill details.

## Tests

Two checked-in guards, run before shipping a change to either skill:

```bash
bash dev/orchestrate/tests/rubric-drift.sh       # the spec-quality rubric stays single-sourced
bash dev/adr/tests/discover-adr-convention.sh    # the ADR ledger/convention parser stays correct
```

## Acknowledgments

These skills were inspired by a LinkedIn post from **Alex DeBold** on testing a new orchestration
process for turning structured decisions into test-first execution plans — the [ORCHESTRATION
diagram](./dev/orchestrate/orchestration.jpeg) that `dev/orchestrate/ANALYSIS.md` critiques comes from
there. Thanks to Alex for sharing it.

> Alex DeBold, *"Testing a new process today…"* — https://www.linkedin.com/posts/alexdebold_testing-a-new-process-today-i-think-this-share-7478820553538158592-BhZn/

The build itself leaned on an **Analysis → Design → Build** discipline where every stage was
adversarially reviewed by Codex to a clean verdict before proceeding; those trails are preserved under
`dev/<skill>/`.
