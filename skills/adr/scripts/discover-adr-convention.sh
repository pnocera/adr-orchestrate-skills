#!/usr/bin/env bash
# discover-adr-convention.sh — READ-ONLY detection of a repo's existing ADR ledger + convention.
# Writes nothing. Prints a single JSON object to stdout (see the schema in the skill's Phase 0).
#
# Usage:  discover-adr-convention.sh [REPO_ROOT]   (defaults to $PWD)
#
# The conductor uses this to conform to the repo's convention instead of imposing a default, and to
# find related/overlapping decisions for the ADR-as-DRY check. It never decides to create anything —
# a repo with no ledger yields empty fields, and the conductor asks the user before writing.
set -euo pipefail

root="${1:-$PWD}"
root="$(cd "$root" 2>/dev/null && pwd -P || echo "$root")"

python3 - "$root" <<'PY'
import sys, os, re, json, glob, subprocess

root = sys.argv[1]

# has_codegraph: check ONLY the target root and (if inside a git repo) its top-level — never arbitrary
# filesystem ancestors, which would pick up an unrelated ~/.codegraph and ground the ADR in the wrong index.
def has_codegraph(target):
    roots = [target]
    try:
        r = subprocess.run(["git", "-C", target, "rev-parse", "--show-toplevel"],
                           capture_output=True, text=True, timeout=5)
        if r.returncode == 0 and r.stdout.strip():
            roots.append(r.stdout.strip())
    except Exception:
        pass
    return any(os.path.isdir(os.path.join(x, ".codegraph")) for x in dict.fromkeys(roots))

# candidate ADR directories, most-conventional first
CANDIDATES = ["docs/adr", "docs/adrs", "doc/adr", "doc/adrs",
              "docs/architecture/decisions", "docs/decisions", "adr", "adrs"]
adr_dir = None
for c in CANDIDATES:
    if os.path.isdir(os.path.join(root, c)):
        adr_dir = c
        break

def read(path, limit=20000):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read(limit)
    except Exception:
        return ""

NUM_RE   = re.compile(r"(\d+)")                       # allow single-digit ledgers (1-foo.md)
DATE_RE  = re.compile(r"(\d{4}-\d{2}-\d{2})")
H_RE     = re.compile(r"^\s{0,3}#{1,6}\s+(.*\S)", re.M)
STATUS_LINE = re.compile(r"(?im)^\s*(?:[-*]\s*)?status\s*[:=]\s*(.+?)\s*$")
STATUS_SEC  = re.compile(r"(?ims)^#{1,6}\s*status\s*$\s*(.+?)\s*$")
# REQUIRE the delimiter, capture only the value. Parse the two supersession directions SEPARATELY:
# "Supersedes: X" (this ADR replaces X) vs "Superseded by: X" (X replaces this ADR) — never conflate.
SUPERSEDES    = re.compile(r"(?im)^\s*(?:[-*]\s*)?supersedes\s*[:=]\s*(.+?)\s*$")
SUPERSEDED_BY = re.compile(r"(?im)^\s*(?:[-*]\s*)?superseded\s+by\s*[:=]\s*(.+?)\s*$")
RELATED       = re.compile(r"(?im)^\s*(?:[-*]\s*)?related(?:\s+adrs?)?\s*[:=]\s*(.+?)\s*$")
# a metadata line = a known label immediately followed by its delimiter. Suffixes are per-label
# (only related/supersedes take one), so real prose like "Status quo:" or "Date format:" stays prose.
META_RE     = re.compile(r"(?i)^\s*(?:[-*]\s*)?(?:"
                         r"status\s*[:=]|date\s*[:=]|deciders?\s*[:=]|tags?\s*[:=]|"
                         r"related(?:\s+adrs?)?\s*[:=]|supersed\w*(?:\s+by)?\s*[:=])")

def first_number(name):
    m = NUM_RE.search(os.path.basename(name))
    return m.group(1) if m else None

def strip_front_matter(txt):
    # drop a leading YAML front-matter block (--- … ---) so its keys aren't mistaken for prose
    lines = txt.splitlines()
    if lines and lines[0].strip() == "---":
        for i in range(1, len(lines)):
            if lines[i].strip() == "---":
                return "\n".join(lines[i + 1:])
    return txt

def is_prose(s):
    return bool(s) and not s.startswith("#") and not s.startswith("---") \
        and not s.startswith("<!--") and not META_RE.match(s)

def summary_excerpt(txt, title):
    lines = strip_front_matter(txt).splitlines()
    # prefer the first prose line under a "## Context" heading
    in_ctx = False
    for line in lines:
        s = line.strip()
        if re.match(r"(?i)^#{1,6}\s*context\b", s):
            in_ctx = True; continue
        if in_ctx:
            if s.startswith("#"): break
            if is_prose(s):
                sent = re.split(r"(?<=[.!?])\s", s)[0]
                return (title + " — " + sent)[:200]
    # fall back to the first prose line anywhere
    for line in lines:
        s = line.strip()
        if is_prose(s):
            sent = re.split(r"(?<=[.!?])\s", s)[0]
            return (title + " — " + sent)[:200]
    return title

existing, widths, statuses = [], [], []
index_file = None
template_style = "none"

if adr_dir:
    dpath = os.path.join(root, adr_dir)
    files = sorted(glob.glob(os.path.join(dpath, "*.md")) + glob.glob(os.path.join(dpath, "*.markdown")))
    for f in files:
        base = os.path.basename(f); low = base.lower()
        if low in ("readme.md", "index.md") or "template" in low:
            if low in ("readme.md", "index.md"):
                index_file = os.path.join(adr_dir, base)
            continue
        txt = read(f)
        num = first_number(base)
        if num:
            widths.append(len(num))
        heads = H_RE.findall(txt)
        title = heads[0] if heads else base
        st = None
        m = STATUS_LINE.search(txt) or STATUS_SEC.search(txt)
        if m:
            st = re.split(r"[\s,;]", m.group(1).strip())[0].strip().strip("*_`").lower()
            if st:
                statuses.append(st)
        date = (DATE_RE.search(txt).group(1) if DATE_RE.search(txt) else None)
        sup = (SUPERSEDES.search(txt).group(1).strip() if SUPERSEDES.search(txt) else None)
        supby = (SUPERSEDED_BY.search(txt).group(1).strip() if SUPERSEDED_BY.search(txt) else None)
        rel = RELATED.search(txt)
        related = [x.strip() for x in re.split(r"[,\s]+", rel.group(1)) if x.strip()] if rel else []
        if template_style == "none":
            tl = txt.lower()
            if "## decision drivers" in tl or "## considered options" in tl:
                template_style = "madr"
            elif "## consequences" in tl and "## context" in tl and "## decision" in tl:
                template_style = "nygard"
            elif heads:
                template_style = "custom"
        existing.append({
            "path": os.path.join(adr_dir, base),
            "number": num, "title": title, "status": st, "date": date,
            "supersedes": sup, "superseded_by": supby, "related": related,
            "summary_excerpt": summary_excerpt(txt, title),
        })

# numbering — width derived from observed filenames (1 for single-digit ledgers)
width = max(widths) if widths else 4
nums = [int(e["number"]) for e in existing if e["number"] and e["number"].isdigit()]
next_num = (max(nums) + 1) if nums else 1
number_format = f"%0{width}d"
status_vocab = sorted(set(statuses))

print(json.dumps({
    "adr_dir": adr_dir,                       # null when the repo has no ADR ledger
    "index_file": index_file,
    "next_number": number_format % next_num,
    "number_format": number_format,
    "status_vocab": status_vocab,             # [] when none observed
    "template_style": template_style,         # nygard | madr | custom | none
    "has_codegraph": has_codegraph(root),
    "existing_adrs": existing,                # [] when none
}, indent=2))
PY
