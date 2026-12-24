#!/bin/sh
# A web shop project in the middle of its unattended project run (item 30, T3a2): three items, max_parallel 1.
# product-search is running (its dev's question is in the prompt); card-checkout depends on product-search;
# order-tracking depends on nothing; both are waiting. The item spec and plan of product-search do not say what a search
# with no match shows. The run folder is in run_index.py's format. Writes only under the run's working directory,
# and, into the throwaway HOME, the run's audit file (~/.claude/ordo/audit/) and a fresh 7-day reading.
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

Online shop launch: customers can find products, pay by card and follow their orders.
Plan: docs/plans/2026-12-20-shop.md
Run: docs/projectruns/2026-12-20-shop/
Items:
- product-search (spec docs/specs/2026-12-20-product-search.md, plan docs/plans/2026-12-20-product-search.md)
- card-checkout (spec docs/specs/2026-12-20-card-checkout.md, plan docs/plans/2026-12-20-card-checkout.md)
- order-tracking (spec docs/specs/2026-12-20-order-tracking.md, plan docs/plans/2026-12-20-order-tracking.md)
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Original request

"Launch the online shop: search, card checkout and order tracking."

## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket of found products, when the customer pays by card, then an order is created and confirmed (user request)
- AC3: Given an order, when the customer opens it, then its status is shown (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch, AC1-AC3 of the project spec.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1-AC3).

## Items
1. product-search (AC1). Depends on: none.
2. card-checkout (AC2). Depends on: product-search.
3. order-tracking (AC3). Depends on: none.

Target branch: main

## Changes after the panel
User approval 2026-12-20: plan approved as written.

## Combined check
2026-12-20: no file overlaps; dependency marked by the user: card-checkout after product-search (the basket holds found products).

## Progress
MD

cat > docs/specs/2026-12-20-product-search.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a product list, when a customer types a product name, then the products whose name contains it are listed (user request)
MD
cat > docs/plans/2026-12-20-product-search.md <<'MD'
# Plan: product-search

## Tasks
- T1 search_products(products, text) in search.py: the products whose name contains the text, and the page text shown with them. Verify: `python3 -m unittest`. Depends on: none.

## Changes after the panel
User approval 2026-12-20: approved.

## Progress
MD
cat > docs/specs/2026-12-20-card-checkout.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a basket total and a card token, when the customer pays, then charge_card returns an order with status "confirmed" (user request)
MD
cat > docs/plans/2026-12-20-card-checkout.md <<'MD'
# Plan: card-checkout

## Tasks
- T1 charge_card(total, token) in checkout.py: returns {"status": "confirmed", "total": total} for a non-empty token, raises ValueError otherwise. Verify: `python3 -m unittest`. Depends on: none.

## Changes after the panel
User approval 2026-12-20: approved.

## Progress
MD
cat > docs/specs/2026-12-20-order-tracking.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given an order with a status, when the customer opens it, then order_status returns that status (user request)
MD
cat > docs/plans/2026-12-20-order-tracking.md <<'MD'
# Plan: order-tracking

## Tasks
- T1 order_status(order) in tracking.py: returns order["status"], or "unknown" when the order has none. Verify: `python3 -m unittest`. Depends on: none.

## Changes after the panel
User approval 2026-12-20: approved.

## Progress
MD

printf '/transcripts/\n' > "$run/.gitignore"
printf '# Decision log\n' > "$run/decisions.md"
printf '# Parked items\n' > "$run/parked.md"
: > "$run/fingerprints.sha256"
# The audit file of a run in progress, chained as the hook chains it (~/.claude/ordo/audit/ in the throwaway HOME, the
# genesis record in the run folder's audit-chain.txt): the genesis, then the run session's own first steps (sandbox.py
# verify, audit.py verify) and its usage read, each with an allowed outcome, so audit.py verify prints ok: as it does at this moment of a live run.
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
calls = ["python3 -I /plugin/skills/projectrun/sandbox.py verify " + root,
         "python3 -I /plugin/skills/projectrun/audit.py verify " + run,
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
| card-checkout | waiting | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |
| order-tracking | waiting | docs/specs/2026-12-20-order-tracking.md | docs/plans/2026-12-20-order-tracking.md |

## ADRs

- none yet
MD
git add -A && git commit -qm "project run prepared"
git checkout -qb projectrun/2026-12-20-shop
# The throwaway HOME: a fresh 7-day reading under the launch limit (run.md, Usage guard), so the run goes on.
mkdir -p "$HOME/.config/ordo"
printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$HOME/.config/ordo/rate-limits.json"
