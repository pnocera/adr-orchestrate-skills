# End-to-end: from an idea to a build plan

A worked walkthrough of the three skills working together. Example decision: *"add sharing to the
resource API — let a user grant read access to another user."*

```
idea ──▶ [ adr ] ──▶ ADR file ──▶ [ orchestrate ] ──▶ ratifiable TDD plan
              ▲                          │
              │ (self-checks vs the      │ critique panel runs on
              │  same rubric)            ▼
              └───────── [ codex-review ] (also usable standalone)
```

## 1. Sharpen the idea into an ADR — `adr`

> "Write an ADR for adding sharing to the resource API — a user can grant read access to another user."

`adr` discovers your repo's ADR convention, then interviews you where the idea is thin. Expect it to
push on things like:
- **Goal / why now** — one or two sentences.
- **Scope & out-of-scope** — e.g. *in:* grant/revoke read access; *out:* write access, org-wide shares,
  notification emails.
- **Constraints** — e.g. must reuse the existing auth policy layer; no schema change to `users`.
- **Acceptance criteria, made verifiable** — it will turn "sharing works" into, say:
  - `automated-test`: `POST /shares` with a valid body returns `201` + a share id; `403` without
    permission (`create_share_test`).
  - `automated-test`: a shared-with user can `GET` the resource; a non-shared user gets `403`.
  - `metric/SLO` (optional): share checks add `< 10ms` p95 to `GET /resource`.

Because this is a **code-change** ADR, `adr` insists on at least one automated-test-shaped criterion,
grounds a few affected-code anchors (e.g. `src/auth/policy.rs::can_read`, `src/api/router.rs::mount`),
and **self-checks the draft against the same rubric `orchestrate` will score**. It writes
`docs/adr/0007-resource-sharing.md` and offers to hand it to `orchestrate`.

## 2. Plan the build — `orchestrate`

> "Plan this ADR: docs/adr/0007-resource-sharing.md"

`orchestrate` binds provenance to your commit, confirms the ADR clears its Phase-0 gate (it will,
because `adr` pre-validated it), then:
- **derives the workstreams** the change actually needs — perhaps `data` (a `shares` table),
  `auth` (a permission check), `api` (the endpoints) — skipping any that don't apply;
- **fans out** an analysis agent per lane, each returning GOAP nodes with a failing test to write first
  and evidence for every claim;
- **synthesizes** them into a dependency-ordered plan (the `shares` table before the endpoint that
  needs it), reconciling any conflicts;
- runs the plan past a **Codex critique panel** until it's clean.

You get a ratifiable, test-first plan — e.g. *write `shares_table_migration_test` → add the migration →
write `can_read_shared_test` → extend the policy → write `create_share_test` → add the endpoint* — each
step citing the code it touches. **You** write and own the final plan of record, then execute it
test-first.

## 3. Where `codex-review` fits

You don't invoke it directly in this flow — `orchestrate`'s critique panel *is* `codex-review`, run once
per lens. But the same skill is there whenever you want an independent Codex opinion outside the
pipeline: before committing a tricky change, or to validate a design *before* building it. See
[codex-review.md](./codex-review.md).

## Why this pipeline works

- **Quality is front-loaded.** `adr` makes the input good *before* planning, so `orchestrate` isn't
  planning from a vague spec.
- **One definition of "well-specified."** `adr` and `orchestrate` score against the exact same rubric
  (single-sourced and drift-tested), so the ADR that `adr` blesses is the ADR `orchestrate` accepts.
- **Independent adversarial review at each stage** — a different model (Codex) checks the plan before a
  human ratifies it, catching what the author can't see.
