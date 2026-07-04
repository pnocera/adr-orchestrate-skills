#!/usr/bin/env bash
# rubric-drift.sh — the single-source-of-truth guard for the spec-quality rubric.
#
# The rubric is authored ONCE, as the JSON block in references/spec-quality.md. Two copies are derived
# from it: the "gate block" fenced by <!-- rubric:gate:begin/end --> in that same file, and the
# RUBRIC_GATE constant fenced by // rubric:gate:begin/end in scripts/orchestrate.workflow.js (the
# workflow has no runtime FS access, so it must embed the block). This test regenerates the gate block
# from the JSON and fails if EITHER derived copy differs from it — so the JSON is the only thing anyone
# edits, and adr (which reads the JSON) can never be scored differently than the workflow gate.
#
# Run before shipping either skill:  bash dev/orchestrate/tests/rubric-drift.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"          # <repo>/dev/orchestrate/tests
repo="$(cd "$here/../../.." && pwd)"           # <repo>
skill="$repo/skills/orchestrate"               # the shippable skill lives under skills/, tests under dev/
spec="$skill/references/spec-quality.md"
wf="$skill/scripts/orchestrate.workflow.js"

[ -f "$spec" ] || { echo "rubric-drift: missing $spec" >&2; exit 2; }
[ -f "$wf" ]   || { echo "rubric-drift: missing $wf" >&2; exit 2; }

python3 - "$spec" "$wf" <<'PY'
import sys, re, json

spec_path, wf_path = sys.argv[1], sys.argv[2]
spec = open(spec_path).read()
wf   = open(wf_path).read()

def fail(msg):
    print(f"rubric-drift: FAIL — {msg}", file=sys.stderr)
    sys.exit(1)

# 1) Parse the ONE authored source: the first ```json fenced block in spec-quality.md
m = re.search(r"```json\s*(.+?)```", spec, re.S)
if not m: fail("no ```json rubric block found in spec-quality.md")
try:
    dims = json.loads(m.group(1))
except Exception as e:
    fail(f"authored JSON rubric does not parse: {e}")
if not isinstance(dims, list) or not dims:
    fail("authored JSON rubric must be a non-empty array")
for d in dims:
    for k in ("id", "label", "pass_condition", "elicitation_hint"):
        if k not in d or not str(d[k]).strip():
            fail(f"rubric dimension missing/empty field '{k}': {d}")

# 2) Regenerate the canonical gate block from the JSON (this is the generation rule).
expected = [f"- {d['label']}: {d['pass_condition']}" for d in dims]

# 3) Extract each derived copy's sentinel region and compare the FULL normalized content — not just
#    the bullet lines — so an extra non-bullet rule inside a region cannot slip through.
def region(text, begin, end, where):
    if text.count(begin) != 1 or text.count(end) != 1:
        fail(f"{where}: expected exactly one {begin!r} and one {end!r}")
    b = text.index(begin); e = text.index(end)
    if e < b:
        fail(f"{where}: {end!r} appears before {begin!r}")
    return text[b + len(begin):e]

def norm(lines):
    return [ln.strip() for ln in lines if ln.strip()]   # drop blank lines only; keep every non-blank line

# spec-quality.md: the region is the bullet block directly.
doc_lines = norm(region(spec, "<!-- rubric:gate:begin -->", "<!-- rubric:gate:end -->", "spec-quality.md").splitlines())

# workflow: the region wraps a JS template literal; the rubric is its string content (between backticks).
wf_region = region(wf, "// rubric:gate:begin", "// rubric:gate:end", "orchestrate.workflow.js")
if "`" not in wf_region or wf_region.count("`") < 2:
    fail("orchestrate.workflow.js: RUBRIC_GATE is not a backtick template literal in the sentinel region")
wf_str = wf_region[wf_region.index("`") + 1: wf_region.rindex("`")]
wf_lines = norm(wf_str.splitlines())

# the workflow must actually USE the constant in the gate prompt
if "${RUBRIC_GATE}" not in wf:
    fail("orchestrate.workflow.js: gatePrompt does not interpolate ${RUBRIC_GATE}")

def diff(expected, got, where):
    if expected != got:
        print(f"rubric-drift: FAIL — {where} does not match the regenerated block", file=sys.stderr)
        print("  expected:", file=sys.stderr); [print("   ", l, file=sys.stderr) for l in expected]
        print("  found:   ", file=sys.stderr); [print("   ", l, file=sys.stderr) for l in got]
        sys.exit(1)

diff(expected, doc_lines, "spec-quality.md gate block")
diff(expected, wf_lines,  "orchestrate.workflow.js RUBRIC_GATE")

print(f"rubric-drift: OK — {len(dims)} dimensions consistent across JSON, spec-quality.md, and the workflow gate.")
PY
