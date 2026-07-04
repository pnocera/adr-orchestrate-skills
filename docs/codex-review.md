# Using `codex-review`

Get an independent second opinion from **Codex** (a different model) on any artifact, or ask Codex a
question — driven through a real interactive Codex TUI in WezTerm. This is what `orchestrate`'s critique
panel runs on, but it's directly useful on its own.

## When to use it
- **Review** any artifact before you commit to it — code, a design/analysis, a document, or a script
  you're about to run. The whole value is a perspective you can't have on your own work.
- **Ask** Codex a question, or consult it on a design *before* you build ("validate this approach").

## Two modes

| Mode | Session | Output |
|---|---|---|
| **review** | a fresh session per review, closed on success | a review file Codex writes, ending in `VERDICT: GO` or `VERDICT: FIXES_REQUIRED` |
| **ask** | one reusable Q&A session per working directory | a self-contained `Q&A` file under `<cwd>/qa/` |

Everything runs through one helper: `skills/codex-review/scripts/codex_session.sh` (deploys to
`~/.claude/skills/codex-review/scripts/codex_session.sh`).

## Reviewing something

The contract: **you write a short instructions file; Codex reads it, writes its review to a file, and
replies `DONE`.**

```bash
codex_session.sh review \
  --workdir /path/to/repo \
  --instructions-file /path/to/repo/reviews/2026-01-02-topic-codex-instructions.md \
  --review-file       /path/to/repo/reviews/2026-01-02-topic-codex-review.md
```

**Keep the instructions minimal.** Say *what* the artifact is and point Codex at it — then let it
discover the change and the risks itself. Over-specifying ("check X, Y, Z") projects your own blind
spots onto the reviewer and defeats the purpose; the sharpest findings come from unguided reviews.

Run it **in the background** and wait for it to return — the helper returns only after the review is
genuinely complete (it waits for the turn to finish, not just for the file to appear). Then:

1. Read the review; the last line is the verdict.
2. **Apply findings across *all* severities** (BLOCKER, WARN, and NIT) that are compatible with your
   intent — the verdict only reflects what *blocks*, but the non-blocking suggestions are part of the
   review. Say so explicitly if you deliberately skip one.
3. On `FIXES_REQUIRED`: apply, then launch a **re-review** (`…-review-r2.md`) that points Codex at its
   *own prior review* and the artifact — don't re-state the findings, let it re-verify.
4. On `GO`: still apply the compatible WARN/NIT suggestions.

## Asking a question

```bash
codex_session.sh ask --text "In one sentence, what does the -ngl flag do in llama.cpp?"
#   ... or:  ask --prompt-file /path/to/cwd/qa/topic-question.md   (for a longer prompt)
```

The answer is saved as a durable `Q&A` record under `<cwd>/qa/`. The highest-leverage use is a **design
consultation before you build** — describe your proposed design, point Codex at the real source, and
ask it to validate or scope the minimal slice. A design Codex approves is far cheaper than a review that
rejects code you already wrote.

## Session management

```bash
codex_session.sh list                       # which sessions are alive
codex_session.sh stop   --session NAME       # close a window
codex_session.sh start                       # pre-open this folder's reusable Q&A window
```

## Tips
- Store instructions/prompt files **in the project** with a unique name (not `/tmp`), so they're a
  durable record next to the review.
- The helper pre-seeds Codex's folder-trust, so running in a fresh directory won't hang on the
  first-time "trust this folder?" dialog.
- If a launch dies at startup, retrying is safe (it refuses to overwrite an existing review file).

## Requirements
- **Claude Code** — https://claude.com/claude-code
- **WezTerm** (`wezterm`, the GUI terminal the Codex TUI runs in) — https://wezterm.org
- The **Codex** CLI (`codex`, on your PATH) — https://github.com/openai/codex
