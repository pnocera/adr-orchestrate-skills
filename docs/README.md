# Documentation

How to use the three skills in this repo. Start here, then dive into the guide you need.

| Skill | What it does | Guide |
|---|---|---|
| **`adr`** | Interviews you to author a *well-specified* Architecture Decision Record. | [adr.md](./adr.md) |
| **`orchestrate`** | Turns a well-specified spec/ADR into a dependency-ordered, test-first plan. | [orchestrate.md](./orchestrate.md) |
| **`codex-review`** | Gets a second opinion / review from **Codex** on any artifact (code, design, doc, script), or asks Codex a question. | [codex-review.md](./codex-review.md) |

**Using them together** — the ADR you write with `adr` is the input `orchestrate` plans from, and
`orchestrate`'s critique panel runs on `codex-review`. See the full worked walkthrough:
[end-to-end.md](./end-to-end.md).

```
your decision ──▶ [ adr ] ──▶ a well-specified ADR ──▶ [ orchestrate ] ──▶ a dependency-ordered,
                                    (spec_path)          └── critique panel ──┐   test-first plan
                                                              runs on          │   (you ratify it)
                                                          [ codex-review ] ◀───┘
```

## Requirements

| Tool | Needed for | Reference |
|---|---|---|
| **Claude Code** | running all three skills (`orchestrate` uses its **Workflow** tool) | https://claude.com/claude-code |
| **Codex** CLI (`codex`) | `codex-review`, and `orchestrate`'s critique panel | https://github.com/openai/codex |
| **WezTerm** (`wezterm`) | the GUI terminal the Codex sessions run in | https://wezterm.org |
| **CodeGraph** (`codegraph`) — *optional* | higher-fidelity code grounding; falls back to `grep`/`glob` when absent | https://www.npmjs.com/package/@colbymchenry/codegraph |
| **`python3`**, **`git`** | `adr`'s read-only discovery script | https://www.python.org · https://git-scm.com |

## Install

Copy the three skill folders to `~/.claude/skills/` as siblings (see the repo
[README](../README.md#install)). Claude Code discovers them automatically; invoke by intent ("write an
ADR for…", "plan this ADR…", "have Codex review this") or by name.

## Which skill do I reach for?

- **"I've decided to do X and want to spec it properly"** → `adr`.
- **"I have a well-specified change and want a build plan"** → `orchestrate` (feed it an ADR/spec).
- **"I want a second opinion on this code/design/doc before I commit"** → `codex-review`.
- **"I have a fuzzy idea and want to go from idea to plan"** → `adr` first (it sharpens the idea),
  then hand off to `orchestrate`.
