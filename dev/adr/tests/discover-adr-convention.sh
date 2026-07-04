#!/usr/bin/env bash
# discover-adr-convention.sh (test) — regression guard for the ADR ledger/convention parser.
#
# This parser has regressed repeatedly on metadata edge cases (Related ADRs:, Status quo:, Superseded
# by:), each previously caught only by throwaway shell checks. This test pins those cases so a future
# regex edit can't silently reverse a ledger relationship or swallow prose. Run before shipping the skill:
#   bash dev/adr/tests/discover-adr-convention.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"                                 # <repo>/dev/adr/tests
repo="$(cd "$here/../../.." && pwd)"                                  # <repo>
discover="$repo/skills/adr/scripts/discover-adr-convention.sh"        # runtime script stays in the skill
[ -x "$discover" ] || { echo "test: missing $discover" >&2; exit 2; }

python3 - "$discover" <<'PY'
import sys, os, json, subprocess, tempfile, shutil

discover = sys.argv[1]
fails = []

def run(root):
    out = subprocess.run(["bash", discover, root], capture_output=True, text=True)
    if out.returncode != 0:
        raise RuntimeError(f"discover failed on {root}: {out.stderr}")
    return json.loads(out.stdout)

def check(name, cond, detail=""):
    print(("  PASS " if cond else "  FAIL ") + name + (f" — {detail}" if not cond and detail else ""))
    if not cond:
        fails.append(name)

def mk(root, rel, text):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w").write(text)

# ── case 1: no ledger ────────────────────────────────────────────────────────
d = tempfile.mkdtemp()
try:
    r = run(d)
    check("no-ledger: adr_dir null", r["adr_dir"] is None)
    check("no-ledger: next 0001", r["next_number"] == "0001")
    check("no-ledger: existing empty", r["existing_adrs"] == [])
    check("no-ledger: has_codegraph false", r["has_codegraph"] is False)
finally:
    shutil.rmtree(d)

# ── case 2: 4-digit nygard ledger, supersession BOTH directions, related, prose ──
d = tempfile.mkdtemp()
try:
    mk(d, "docs/adr/0003-old.md", "# 3. Old approach\n- Superseded by: 0004\n## Context\nStatus quo: clients call /v1 directly.\n## Decision\nx\n## Consequences\ny\n")
    mk(d, "docs/adr/0004-new.md", "# 4. New approach\n- Supersedes: 0003\n- Related ADRs: 0001, 0002\nStatus: accepted\n## Context\nDate format: clients send mixed ISO and epoch.\n## Decision\nx\n## Consequences\ny\n")
    r = run(d)
    check("ledger: adr_dir docs/adr", r["adr_dir"] == "docs/adr")
    check("ledger: next 0005", r["next_number"] == "0005", r["next_number"])
    check("ledger: format %04d", r["number_format"] == "%04d")
    check("ledger: nygard style", r["template_style"] == "nygard", r["template_style"])
    by = {e["number"]: e for e in r["existing_adrs"]}
    a3, a4 = by["0003"], by["0004"]
    check("supersession dir: 0003 superseded_by 0004", a3["supersedes"] is None and a3["superseded_by"] == "0004", str(a3))
    check("supersession dir: 0004 supersedes 0003", a4["supersedes"] == "0003" and a4["superseded_by"] is None, str(a4))
    check("related: numbers only", a4["related"] == ["0001", "0002"], str(a4["related"]))
    check("prose kept: 'Status quo:' is the excerpt", a3["summary_excerpt"].endswith("Status quo: clients call /v1 directly."), a3["summary_excerpt"])
    check("prose kept: 'Date format:' is the excerpt", a4["summary_excerpt"].endswith("Date format: clients send mixed ISO and epoch."), a4["summary_excerpt"])
finally:
    shutil.rmtree(d)

# ── case 3: single-digit ledger numbering ────────────────────────────────────
d = tempfile.mkdtemp()
try:
    mk(d, "adr/1-use-pg.md", "# 1. Use PG\nStatus: accepted\n## Context\nWe need a store.\n")
    r = run(d)
    check("single-digit: next 2", r["next_number"] == "2", r["next_number"])
    check("single-digit: format %01d", r["number_format"] == "%01d", r["number_format"])
finally:
    shutil.rmtree(d)

# ── case 4: YAML front matter with no ## Context prose ───────────────────────
d = tempfile.mkdtemp()
try:
    mk(d, "docs/adr/0005-sharing.md", "---\ntitle: Add sharing\nstatus: proposed\nadr: 5\n---\n# 5. Add sharing\nSharing lets a user grant read access to a resource.\n")
    r = run(d)
    e = r["existing_adrs"][0]
    check("front-matter: excerpt is prose, not metadata",
          "title:" not in e["summary_excerpt"] and "status" not in e["summary_excerpt"].lower()
          and "Sharing lets a user grant" in e["summary_excerpt"], e["summary_excerpt"])
finally:
    shutil.rmtree(d)

# ── case 5: has_codegraph at target root only (no arbitrary ancestor climb) ───
d = tempfile.mkdtemp()
try:
    os.makedirs(os.path.join(d, ".codegraph"))
    os.makedirs(os.path.join(d, "sub"))
    check("codegraph: true at root", run(d)["has_codegraph"] is True)
    # a subdir that is NOT a git repo must NOT see the parent's .codegraph
    check("codegraph: subdir (non-git) does not climb", run(os.path.join(d, "sub"))["has_codegraph"] is False)
finally:
    shutil.rmtree(d)

print()
if fails:
    print(f"discover-adr-convention test: FAIL — {len(fails)} case(s): {', '.join(fails)}", file=sys.stderr)
    sys.exit(1)
print("discover-adr-convention test: OK — all cases pass.")
PY
