# Final Re-review (round 8)

## Findings

WARN: `node_merges.from` still has one invalid source case that is accepted: a self-merge where `from` contains the surviving `into` id. The contract says every `from` id must be absent from `nodes` (`skill/references/goap-schema.md:171-173`), but `skill/scripts/orchestrate.workflow.js:272-278` skips validation when `f === m.into` before checking `idSet.has(f)`. I extracted `planProblems` and verified that a plan with `node_merges:[{from:["a"],into:"a"}]` and `a` still present returns no problems. This does not let a lane or effect vanish, but it leaves the ratifiable merge ledger self-inconsistent and means the r7 warning is not fully closed. Fix: remove the `if (f === m.into) return` shortcut, or replace it with an explicit problem such as `node_merges.from 'a' equals into 'a' and still survives in nodes`; keep the existing `idSet.has(f)` check as the general guard.

## Prior Finding Recheck

The two r7 blockers are fixed. A falsey derive result now returns `{blocked:true, gaps:["derive-workstreams failed to return a valid result"]}` and only an explicit `route:"noop"` returns no-op (`skill/scripts/orchestrate.workflow.js:459-461`). The fan-out lane-loss path is also fixed: `GOAP_NODES_SCHEMA.nodes` has `minItems:1` in both the script and schema docs (`skill/scripts/orchestrate.workflow.js:127-130`, `skill/references/goap-schema.md:85-94`), and the workflow now performs an index-preserving post-`parallel` check that blocks with the offending lane ids before flattening (`skill/scripts/orchestrate.workflow.js:483-489`).

The r7 merge-source warning is mostly fixed: fabricated `from` ids, empty `from[]`, duplicate source mappings, missing `into`, and `from` ids that still survive as separate nodes are all checked before a merge target is trusted (`skill/scripts/orchestrate.workflow.js:267-279`). The remaining self-merge exception above is an audit-ledger validity gap, not a reopened silent-drop path.

VERDICT: GO
