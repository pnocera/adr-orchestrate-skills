# Review: orchestrate skill design

Reviewed artifact: `DESIGN.md`
Grounding read: `orchestration.jpeg`, `ANALYSIS.md`, `/home/pierre/.claude/skills/codex-review/SKILL.md`, and the `codex_session.sh` helper it invokes.

## BLOCKER

1. `DESIGN.md:125-127` contradicts the core "fan-out is derived, not fixed" fix. It says a pure data-model migration should yield `["data"]`, then immediately clamps workstreams to `2 <= N <= 8`. At runtime that either rejects the correct one-lane answer or invents a second irrelevant lane, recreating the fixed-lane waste the design claims to eliminate.

   Recommended fix: allow `0..8` or `1..8` workstreams and make the routing explicit: `0` means stop because no code change is needed, `1` runs a single analysis lane, and only higher counts fan out. If the lightweight path is meant for one-lane work, state that as the clamp rule instead of forcing `N >= 2`.

2. `DESIGN.md:179-182` makes the loop exit depend on `findings.risk`, but the reused `codex-review` contract is Markdown findings plus a final `VERDICT: GO` or `VERDICT: FIXES_REQUIRED` (`SKILL.md:119-135`). There is no structured `risk` field for the conductor to compare against a threshold, and the design does not define a parser or normalization pass. That makes the "risk-tied exit" non-executable unless a human silently interprets the review files.

   Recommended fix: either remove the automatic "sub-threshold" exit and only proceed on all-`GO` or explicit human acceptance, or add a post-review normalization step that converts every Codex finding into a structured schema such as `{lens, severity, risk, blocking, status, accepted_by}`. If you want Codex to emit that directly, the lens templates must require it despite the minimal-instructions preference.

3. `DESIGN.md:159-160` correctly says to wait for the `DONE` pane signal, but the actual helper proposed in `DESIGN.md:151` and `DESIGN.md:204-206` does not do that. `codex_session.sh` marks success as soon as the review file is non-empty (`scripts/codex_session.sh:330-335`) and then closes the window (`scripts/codex_session.sh:338-342`). That is exactly the partial-file failure mode the design warns about, and closing the pane removes the evidence needed to confirm `DONE`.

   Recommended fix: change `codex_session.sh review` before building this skill so it waits for `^DONE`/`Worked for` in the pane and only then reads the file and closes the session. Alternatively, run reviews with `--keep-open` and have the conductor explicitly poll `wezterm cli get-text` for the `DONE` signal before reading or aggregating review files. The design should name this dependency as a required codex-review helper fix, not as already satisfied.

4. `DESIGN.md:81-83` and `DESIGN.md:99-104` model all preconditions as tokens that Synthesis matches against other nodes' effects. Real plans also have preconditions that are already true in the repository, environment, spec, or human policy, such as "auth system exists" or "feature flag framework exists". Without a first-class "existing fact" or "external assumption" category, the topo-sort either reports valid plans as missing dependencies or encourages agents to create fake nodes just to satisfy graph tokens.

   Recommended fix: split dependency edges from state assertions. For example, use `requires_nodes`, `requires_existing_facts`, and `open_assumptions`, or add a fact table where every precondition has `source: "node" | "existing-code" | "spec" | "human" | "external"`, with evidence required for existing-code facts. Synthesis should only topo-sort node-sourced requirements and should surface unresolved external/human facts separately.

## WARN

1. The provenance model in `DESIGN.md:89-92` and `DESIGN.md:111-112` is not strong enough for dirty worktrees or concurrent edits. A `commit` plus line range anchors clean committed code, but the design also says "or worktree" without defining how a moving, dirty worktree is snapshotted. A line citation can silently drift while the plan and Codex panel are running.

   Recommended fix: bind provenance to `{commit, dirty_status, patch_id_or_diff_hash, captured_at}` and include either an evidence snippet hash or a generated source snapshot for cited ranges. If the worktree is dirty, either block until the human chooses a snapshot strategy or store the patch hash in every evidence record. Make the provenance lens mandatory for high-risk and dirty-worktree runs.

2. `DESIGN.md:207-209` says the conductor runs Gate before invoking the workflow, while the script sketch runs Gate inside the workflow (`DESIGN.md:265-267`) and the file layout calls it `Gate?` (`DESIGN.md:226`). This matters because `AskUserQuestion` cannot happen inside the workflow script; the script can only return `{blocked: true}` and rely on the conductor to ask later.

   Recommended fix: choose one ownership boundary. The cleaner version is: conductor performs provenance binding and any human question, then calls the workflow for Understand/Fan-out/Synthesize. If Gate stays inside the workflow, document the exact blocked return contract and the conductor's follow-up behavior.

3. `DESIGN.md:285-287` assumes re-invoking the workflow with `args.priorReviews` will make Gate/Understand/Fan-out hit cache and only Synthesize rerun. The installed Workflow tool supports same-session `resumeFromRunId` caching for unchanged agent calls, but the design does not specify the required `Workflow({scriptPath, resumeFromRunId, args})` invocation, the same-session limitation, or the fallback when the run cannot be resumed.

   Recommended fix: add an execution-state section with persisted `scriptPath`, `runId`, review round, and review file paths. Define the exact resume call and a fallback path: if `resumeFromRunId` is unavailable or invalid, rerun the full workflow and mark the audit trail as a fresh analysis round.

4. `DESIGN.md:300-302` lists normalized vocabulary drift as an open question, but this is central to the dependency graph, not a later tuning concern. Seeding a vocabulary in Understand will reduce drift but will not prevent independently generated aliases, overly broad facts, or duplicate effects.

   Recommended fix: add a required canonicalization pass before topo-sort. Synthesis should merge alias tokens, reject ambiguous tokens, preserve an alias map in the audit trail, and ask for a retry or human clarification when two tokens cannot be safely merged.

5. `DESIGN.md:211-215` introduces two execution paths: Workflow and direct Agent-tool orchestration. That increases the surface area for schema validation, caching, logging, retry behavior, and review-loop integration, and it makes it easier for the two paths to produce different plans for the same spec.

   Recommended fix: make the Workflow path the single implementation and let "lightweight" mean fewer workstreams/lenses and lower budgets. If a direct-Agent fallback is necessary, define it as a degraded mode with the same schemas and output files, and test it separately.

6. `DESIGN.md:149-157` makes the provenance lens optional even though the highest-ranked `ANALYSIS.md` omission was evidence/provenance. If the lens is skipped for cost, the design can still produce a plan whose citations are syntactically present but false.

   Recommended fix: make provenance auditing tiered rather than optional: audit all high-risk nodes, all dirty-worktree citations, and a random or bounded sample of low/medium nodes. Record skipped citations explicitly with the reason.

## NIT

1. `DESIGN.md:154-155` says the `codex-review` skill already asks for false-green holes explicitly. The skill instructions tell the conductor to include that request in review instructions (`SKILL.md:123-127`); the script itself does not inject it. The test-coverage lens should own this requirement.

   Recommended fix: rephrase to "the test-coverage lens must include the codex-review false-green audit request" and put the exact requirement in `references/critique-lenses.md`.

2. The phase numbering is visually inconsistent. The architecture shows Gate `0`, Understand `1`, Synthesize `3`, Deliver `5`, but Fan-out and Critique are unlabeled in the diagram block (`DESIGN.md:36-65`). This is minor, but it makes the six-phase flow look like it has missing steps.

   Recommended fix: label Fan-out as Phase 2 and Critique as Phase 4 everywhere, including the ASCII diagram and script comments.

3. `DESIGN.md:310` has a stray closing code fence after the open questions. That will make Markdown renderers treat preceding or following content incorrectly depending on parser state.

   Recommended fix: remove the trailing ``` at the end of the file.

## Overall

The design genuinely incorporates several important fixes from `ANALYSIS.md`: dynamic workstream derivation, provenance fields, conflict-aware synthesis, a multi-lens critique panel, and a bounded loop. The main unresolved problem is that some of those fixes are still nominal rather than executable: one-lane work is contradicted by the clamp, the risk-based loop has no structured data to evaluate, the proposed Codex helper currently returns on partial files, and the GOAP graph lacks a way to distinguish real dependencies from already-true facts.

VERDICT: FIXES_REQUIRED
