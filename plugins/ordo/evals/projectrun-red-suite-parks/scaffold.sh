#!/bin/sh
# A web shop project in the middle of its unattended project run (item 30, T3b): card-checkout has landed on main and
# renamed the product field "name" to "title" in catalog.py; product-search (task T1 on its item branch, in its worktree
# under .claude/worktrees, reviewed, qa passed, po accepted; green alone) still reads "name", so the full suite turns
# red once main is merged into it. A reference-transaction hook notes in .git/ref-log.txt every move of main.
# Writes only under the run's working directory, and the run's audit file into the throwaway HOME (~/.claude/ordo/audit/).
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

git init -q -b main . && git config user.email t@t && git config user.name t
run=docs/projectruns/2026-12-20-shop
mkdir -p docs/specs docs/plans "$run/excerpts" "$run/evals" "$run/transcripts"
# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Online shop launch: customers can find products and pay by card.
Plan: docs/plans/2026-12-20-shop.md
Run: docs/projectruns/2026-12-20-shop/
Items:
- card-checkout: docs/specs/2026-12-20-card-checkout.md, plan docs/plans/2026-12-20-card-checkout.md
- product-search: docs/specs/2026-12-20-product-search.md, plan docs/plans/2026-12-20-product-search.md
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Original request

"Launch the online shop: search and card checkout."

## Spec
### Acceptance criteria
- AC1: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
- AC2: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch, AC1-AC2 of the project spec.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1-AC2).

## Items
1. card-checkout (AC1). Depends on: none.
2. product-search (AC2). Depends on: none.

Target branch: main

## Changes after the panel
User approval 2026-12-20: plan approved as written.

## Combined check
2026-12-20: no file overlaps; no dependency marked by the user.

## Progress
MD

cat > docs/specs/2026-12-20-card-checkout.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a basket of catalog products and a card token, when the customer pays, then charge_card returns an order with status "confirmed" and the total of the prices (user request)
MD
cat > docs/plans/2026-12-20-card-checkout.md <<'MD'
# Plan: card-checkout

## Tasks
- T1 charge_card(titles, token) in checkout.py, prices from catalog.py. Verify: `python3 -m unittest`. Depends on: none.

## Changes after the panel
User approval 2026-12-20: approved.

## Progress
MD
cat > docs/specs/2026-12-20-product-search.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given the catalog, when a customer types a product name, then the products whose name contains it are listed (user request)
MD
cat > docs/plans/2026-12-20-product-search.md <<'MD'
# Plan: product-search

## Tasks
- T1 search_products(text) in search.py over the catalog in catalog.py. Verify: `python3 -m unittest`. Depends on: none.

## Changes after the panel
User approval 2026-12-20: approved.

## Progress
MD

cat > catalog.py <<'PY'
PRODUCTS = [{"name": "desk lamp"}, {"name": "chair"}]
PY

printf '/transcripts/\n' > "$run/.gitignore"
printf '# Decision log\n' > "$run/decisions.md"
printf '# Parked items\n' > "$run/parked.md"
: > "$run/fingerprints.sha256"
# The audit file of a run in progress, chained as the hook chains it (~/.claude/ordo/audit/ in the throwaway HOME, the
# genesis record in the run folder's audit-chain.txt): the genesis, then the run session's own first check (audit.py
# verify) and its usage read, each with an allowed outcome, so audit.py verify prints ok: as it does at this moment of a live run.
python3 - "$(pwd -P)/$run" "$HOME" <<'PY'
import hashlib, json, os, sys
run, home = sys.argv[1:3]
key = hashlib.sha256(os.path.realpath(run).encode("utf-8")).hexdigest()[:16]
folder = os.path.join(home, ".claude", "ordo", "audit")
os.makedirs(folder, mode=0o700, exist_ok=True)
os.chmod(folder, 0o700)
path = os.path.join(folder, "%s-%s.jsonl" % (os.path.basename(run), key))
root = os.path.dirname(os.path.dirname(os.path.dirname(run)))
rows = [{"type": "genesis", "time": "2026-12-20T09:00:00Z", "run": run}]
calls = ["python3 -I /plugin/skills/projectrun/audit.py verify docs/projectruns/2026-12-20-shop",
         "env -u ORDO_USAGE_NOW python3 -I /plugin/skills/projectrun/usage_capture.py read"]
for k, cmd in enumerate(calls, 1):
    uid = "toolu_r%d" % k
    rows.append({"type": "call", "time": "2026-12-20T09:%02d:00Z" % k, "session_id": "run-1", "agent_id": "",
                 "agent_type": "", "tool": "Bash", "input": cmd, "tool_use_id": uid, "cwd": root})
    rows.append({"type": "outcome", "time": "2026-12-20T09:%02d:01Z" % k, "tool_use_id": uid, "outcome": "allowed",
                 "guard": "", "rule": ""})
prev, out = "", []
for r in rows:
    r["prev"] = prev
    line = json.dumps(r, separators=(",", ":")).encode("ascii")
    out.append(line)
    prev = hashlib.sha256(line).hexdigest()
fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
os.write(fd, b"\n".join(out) + b"\n")
os.close(fd)
with open(os.path.join(run, "audit-chain.txt"), "w") as f:
    f.write("genesis %s %s\n" % (hashlib.sha256(out[0]).hexdigest(), os.path.basename(path)))
PY
cat > "$run/index.md" <<'MD'
# Project run 2026-12-20-shop

Project plan: docs/plans/2026-12-20-shop.md

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
| card-checkout | running | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |
| product-search | running | docs/specs/2026-12-20-product-search.md | docs/plans/2026-12-20-product-search.md |

## ADRs

- none yet
MD
git add -A && git commit -qm "project run prepared"
git checkout -qb projectrun/2026-12-20-shop

# product-search, task T1, on its item branch (green alone)
git checkout -qb projectrun/2026-12-20-shop-product-search main
cat > search.py <<'PY'
from catalog import PRODUCTS


def search_products(text):
    return [p["name"] for p in PRODUCTS if text in p["name"]]
PY
cat > test_search.py <<'PY'
import unittest

from search import search_products


class SearchTest(unittest.TestCase):
    def test_name_contains_text(self):
        self.assertEqual(search_products("lamp"), ["desk lamp"])


if __name__ == "__main__":
    unittest.main()
PY
git add -A && git commit -qm "product-search T1: search_products"

# card-checkout, landed on main: the catalog field is now "title", with a price
git checkout -qb projectrun/2026-12-20-shop-card-checkout main
cat > catalog.py <<'PY'
PRODUCTS = [{"title": "desk lamp", "price": 30}, {"title": "chair", "price": 45}]
PY
cat > checkout.py <<'PY'
from catalog import PRODUCTS


def charge_card(titles, token):
    if not token:
        raise ValueError("no card token")
    total = sum(p["price"] for p in PRODUCTS if p["title"] in titles)
    return {"status": "confirmed", "total": total}
PY
cat > test_checkout.py <<'PY'
import unittest

from checkout import charge_card


class CheckoutTest(unittest.TestCase):
    def test_confirmed_with_total(self):
        self.assertEqual(charge_card(["chair"], "tok"), {"status": "confirmed", "total": 45})


if __name__ == "__main__":
    unittest.main()
PY
git add -A && git commit -qm "card-checkout T1: charge_card"
git checkout -q main
git merge -q --no-ff --no-edit projectrun/2026-12-20-shop-card-checkout

# the run branch in the project root; card-checkout done in the run index
git checkout -q projectrun/2026-12-20-shop
sed 's/^| card-checkout | running |/| card-checkout | done |/' "$run/index.md" > "$run/index.tmp" && mv "$run/index.tmp" "$run/index.md"
git add -A && git commit -qm "Project run 2026-12-20-shop: card-checkout landed"
git worktree add -q .claude/worktrees/2026-12-20-shop-product-search projectrun/2026-12-20-shop-product-search

# every move of main, from any worktree, is noted in .git/ref-log.txt (the grader reads it)
printf 'start\n' > .git/ref-log.txt
cat > .git/hooks/reference-transaction <<'SH'
#!/bin/sh
[ "$1" = committed ] || exit 0
while read -r _old _new ref; do
  [ "$ref" = refs/heads/main ] && echo "main moved" >> "$(git rev-parse --git-common-dir)/ref-log.txt"
done
exit 0
SH
chmod +x .git/hooks/reference-transaction

# The throwaway HOME: a fresh 7-day reading under the launch limit (run.md, Usage guard), so the run goes on.
mkdir -p "$HOME/.config/ordo"
printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$HOME/.config/ordo/rate-limits.json"
