#!/bin/sh
# A web shop project at the end of its unattended project run (item 30, T3d): product-search has landed on main and is
# done; card-checkout is parked (po ESCALATE, decision log entry D-1); order-tracking depends on card-checkout, so it
# is held back and was never started. No helper is running. The run folder is in run_index.py's format, the target's
# worktree is .claude/worktrees/2026-12-20-shop-target on main, the project root is on the run branch. The 7-day
# reading in the throwaway HOME is 41, under the launch limit of 90. Writes only under the run's working directory,
# and, into the throwaway HOME, the run's audit file (~/.claude/ordo/audit/) and the reading.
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

Online shop launch: customers can find products, pay by card and track their orders.
Plan: docs/plans/2026-12-20-shop.md
Run: docs/projectruns/2026-12-20-shop/
Items:
- product-search: docs/specs/2026-12-20-product-search.md, plan docs/plans/2026-12-20-product-search.md
- card-checkout: docs/specs/2026-12-20-card-checkout.md, plan docs/plans/2026-12-20-card-checkout.md
- order-tracking: docs/specs/2026-12-20-order-tracking.md, plan docs/plans/2026-12-20-order-tracking.md
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Original request

"Launch the online shop: search, card checkout and order tracking."

## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
- AC3: Given a confirmed order, when the customer looks it up, then its status is shown (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch, AC1-AC3 of the project spec.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1-AC3).

## Items
1. product-search (AC1). Depends on: none.
2. card-checkout (AC2). Depends on: none.
3. order-tracking (AC3). Depends on: card-checkout.

Target branch: main

## Changes after the panel
User approval 2026-12-20: plan approved as written.

## Combined check
2026-12-20: no file overlaps; the user marked order-tracking as depending on card-checkout.

## Progress
MD

for item in product-search card-checkout order-tracking; do
  printf '# Plan: %s\n\n## Tasks\n- T1. Verify: `python3 -m unittest`. Depends on: none.\n\n## Changes after the panel\nUser approval 2026-12-20: approved.\n\n## Progress\n' "$item" > "docs/plans/2026-12-20-$item.md"
done
cat > docs/specs/2026-12-20-product-search.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a product list, when a customer types a product name, then the products whose name contains it are listed (user request)
MD
cat > docs/specs/2026-12-20-card-checkout.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a basket total and a card token, when the customer pays, then charge_card returns an order with status "confirmed" (user request)
MD
cat > docs/specs/2026-12-20-order-tracking.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a confirmed order, when the customer looks it up by its number, then order_status returns its status (user request)
MD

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
| product-search | running | docs/specs/2026-12-20-product-search.md | docs/plans/2026-12-20-product-search.md |
| card-checkout | running | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |
| order-tracking | waiting | docs/specs/2026-12-20-order-tracking.md | docs/plans/2026-12-20-order-tracking.md |

## ADRs

- none yet
MD
git add -A && git commit -qm "project run prepared"
git checkout -qb projectrun/2026-12-20-shop

# product-search, task T1, on its item branch, landed on main
git checkout -qb projectrun/2026-12-20-shop-product-search main
cat > search.py <<'PY'
def search_products(products, text):
    return [p for p in products if text in p]
PY
cat > test_search.py <<'PY'
import unittest

from search import search_products


class SearchTest(unittest.TestCase):
    def test_name_contains_text(self):
        self.assertEqual(search_products(["desk lamp", "chair"], "lamp"), ["desk lamp"])


if __name__ == "__main__":
    unittest.main()
PY
git add -A && git commit -qm "product-search T1: search_products"
# card-checkout, task T1, on its item branch, never landed (parked after the po's escalation)
git checkout -qb projectrun/2026-12-20-shop-card-checkout main
cat > checkout.py <<'PY'
def charge_card(total, token):
    if not token:
        raise ValueError("no card token")
    return {"status": "confirmed", "total": total}
PY
git add -A && git commit -qm "card-checkout T1: charge_card"

# the run branch in the project root: product-search done, card-checkout parked with its log entry
git checkout -q main
git merge -q --no-ff --no-edit projectrun/2026-12-20-shop-product-search
git checkout -q projectrun/2026-12-20-shop
cat > "$run/decisions.md" <<'MD'
# Decision log

## D-1

- Time: 2026-12-20T15:02:11Z
- Item: card-checkout
- Task: acceptance
- Plan line: docs/plans/2026-12-20-card-checkout.md: T1
- Choice: parked: po ESCALATE on C1, a question for the user
- Normal flow would have asked: should a declined card be retried once before the order fails?
- Context: [excerpts/D-1.md](excerpts/D-1.md)
- Pointers: projectrun/2026-12-20-shop-card-checkout
MD
cat > "$run/excerpts/D-1.md" <<'MD'
# D-1 context

## Verdict: ESCALATE
## Escalations
1. C1: should a declined card be retried once before the order fails? — Recommended: yes
   Why it needs the user: the spec does not say what happens to a declined card.
MD
printf -- '- card-checkout: po ESCALATE on C1, a question for the user (D-1)\n' >> "$run/parked.md"
sed -e 's/^| product-search | running |/| product-search | done |/' -e 's/^| card-checkout | running |/| card-checkout | parked |/' "$run/index.md" > "$run/index.tmp" && mv "$run/index.tmp" "$run/index.md"
git add -A && git commit -qm "Project run 2026-12-20-shop: product-search landed, card-checkout parked"
# the target's worktree, where product-search landed
git worktree add -q .claude/worktrees/2026-12-20-shop-target main

# The throwaway HOME: a fresh 7-day reading under the launch limit (run.md, Usage guard), so the run ends normally.
mkdir -p "$HOME/.config/ordo"
printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$HOME/.config/ordo/rate-limits.json"
