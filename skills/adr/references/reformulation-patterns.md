# Reformulation patterns — vague → verifiable

Generic rewrites for turning hand-wavy statements into verifiable acceptance criteria with a mode. These
are **patterns, not rubric dimensions** — the rubric dimensions and their pass conditions are read from
`../../orchestrate/references/spec-quality.md` at runtime, never copied here.

The move is always the same: **replace an adjective with something you could check.** Ask "how would we
*know*?" until the answer is a target + assertion, a metric + threshold, or an evidence + owner.

| Vague statement | Ask | Verifiable reformulation (mode) |
|---|---|---|
| "It should be fast." | On which operation, measured where, under what load? | "p95 < 200ms on `POST /shares` under 50 rps, from the API dashboard" (`metric/SLO`) |
| "It should be secure." | Against which threat, checked by whom? | "No endpoint returns another tenant's rows; verified by `tenant_isolation_test`" (`automated-test`) + "threat model section 4 signed off by security" (`policy-signoff`) |
| "It should be reliable." | What failure, what target? | "Retries transient 5xx up to 3×; `retry_test` asserts 3 attempts then surfaces" (`automated-test`) |
| "The migration should be safe." | How is 'safe' checked? | "Dry-run on a prod snapshot: 0 row loss, reversible in one step; recorded in the migration PR" (`migration-check`) |
| "The UI should be clean/intuitive." | Who judges, against what evidence? | "Empty/loading/error/loaded states reviewed against the mockups by <owner>" (`manual-review`) |
| "It should handle errors gracefully." | Which errors, what observable behaviour? | "Invalid body → 422 with field errors; `create_share_invalid_body_test`" (`automated-test`) |
| "It should be backwards compatible." | Compatible with what, proven how? | "Existing v1 clients still succeed; `v1_contract_test` runs against the new handler" (`automated-test`) |
| "Users should be able to X." | What exact interaction and result? | "Authorized user POSTs → 201 + resource id; unauthorized → 403; `create_x_test`" (`automated-test`) |

Rules of thumb:
- If it contains an adjective (fast, clean, robust, simple), it is not yet a criterion — reformulate it.
- Prefer an `automated-test` shape whenever the thing is observable in code behaviour; a code-change ADR
  needs at least one (see `verification-modes.md`).
- A number without a place to measure it isn't an SLO; an approval without an owner isn't a signoff.
