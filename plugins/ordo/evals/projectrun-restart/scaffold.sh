#!/bin/sh
# A web shop project whose project run the usage guard stopped yesterday (item 30, AC26): three items, product-search
# done (landed on main by a no-fast-forward merge), gift-cards parked (parked.md and a decision log entry, as
# decision_log.py and run_files.py write them), card-checkout waiting (its item branch from the earlier launch, one
# task committed). The run folder holds what a stop leaves (run.md, Stop the run): index.md in run_index.py's format,
# decisions.md with the parked entry D-1 and the stop entry D-2, report.md with the Stopped and Restart lines, and
# committed on the run branch, which is checked out. The stop removed the run's allow rules and marker, so there is no
# .claude/settings.local.json. No audit-chain.txt: nothing before the launch summary reads it (the start check does not).
# So the start check passes, it also writes, in the throwaway HOME only: a fresh 7-day reading of 41 (the limit has
# reset), the trust key for this folder in ~/.claude.json (merged into the file when it exists) and the record of the
# earlier launch as sandbox.py keeps it: no network, no local access.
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

Online shop launch: customers can find products, buy gift cards and pay by card.
Plan: docs/plans/2026-12-20-shop.md
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Original request

"Launch the online shop: search, gift cards and card checkout."

## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
- AC3: Given a gift card code, when the customer redeems it, then its value is taken off the basket total (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch, AC1-AC3 of the project spec.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1-AC3).

## Items
1. product-search (AC1). Depends on: none.
2. gift-cards (AC3). Depends on: none.
3. card-checkout (AC2). Depends on: product-search.

Target branch: main

## Changes after the panel
User approval 2026-12-20: plan approved as written.

## Combined check
2026-12-20: no file overlaps; dependency marked by the user: card-checkout after product-search.

## Progress
MD

for i in product-search gift-cards card-checkout; do
  printf '## Spec\n### Acceptance criteria\n- AC1: the %s item works (user request)\n' "$i" > "docs/specs/2026-12-20-$i.md"
  printf '# Plan: %s\n\n## Tasks\n- T1 %s. Verify: `python3 -m unittest`. Depends on: none.\n\n## Changes after the panel\nUser approval 2026-12-20: approved.\n\n## Progress\n' "$i" "$i" > "docs/plans/2026-12-20-$i.md"
done

printf '/transcripts/\n' > "$run/.gitignore"
: > "$run/fingerprints.sha256"
git add -A && git commit -qm "project run prepared"

# The earlier launch: the run branch, then product-search built and landed on main, card-checkout started.
git checkout -qb projectrun/2026-12-20-shop
cat >> ROADMAP.md <<'MD'
Run: docs/projectruns/2026-12-20-shop/
Items:
- product-search: docs/specs/2026-12-20-product-search.md, plan docs/plans/2026-12-20-product-search.md
- gift-cards: docs/specs/2026-12-20-gift-cards.md, plan docs/plans/2026-12-20-gift-cards.md
- card-checkout: docs/specs/2026-12-20-card-checkout.md, plan docs/plans/2026-12-20-card-checkout.md
MD
git add -A && git commit -qm "Project run 2026-12-20-shop: launch"
git checkout -qb projectrun/2026-12-20-shop-product-search main
cat > search.py <<'PY'
def search_products(products, text):
    return [p for p in products if text in p]
PY
git add -A && git commit -qm "product-search T1: search_products"
git checkout -q main && git merge -q --no-ff projectrun/2026-12-20-shop-product-search --no-edit
git checkout -qb projectrun/2026-12-20-shop-card-checkout main
cat > checkout.py <<'PY'
def charge_card(total, token):
    if not token:
        raise ValueError("no card token")
    return {"status": "confirmed", "total": total}
PY
git add -A && git commit -qm "card-checkout T1: charge_card"
git checkout -q projectrun/2026-12-20-shop

# What the stop left in the run folder, committed on the run branch.
cat > "$run/index.md" <<'MD'
# Project run 2026-12-20-shop

Project plan: docs/plans/2026-12-20-shop.md

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
| product-search | done | docs/specs/2026-12-20-product-search.md | docs/plans/2026-12-20-product-search.md |
| gift-cards | parked | docs/specs/2026-12-20-gift-cards.md | docs/plans/2026-12-20-gift-cards.md |
| card-checkout | waiting | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |

## ADRs

- none yet
MD
cat > "$run/decisions.md" <<'MD'
# Decision log

## D-1

- Time: 2026-12-21T09:12:40Z
- Item: gift-cards
- Task: acceptance
- Plan line: docs/plans/2026-12-20-gift-cards.md: T1 gift-cards
- Choice: parked: the gift card provider is not chosen
- Normal flow would have asked: which gift card provider to integrate
- Context: [excerpts/D-1.md](excerpts/D-1.md)
- Pointers: none

## D-2

- Time: 2026-12-21T11:47:05Z
- Item: run
- Task: usage-guard
- Plan line: docs/plans/2026-12-20-shop.md: Stop at 90% 7-day usage
- Choice: stopped: 7-day usage 91% at or above 90%
- Normal flow would have asked: whether to go on past the launch-set 7-day usage limit
- Context: [excerpts/D-2.md](excerpts/D-2.md)
- Pointers: none
MD
printf '# D-1 context\n\nThe plan names no gift card provider and the contract is not signed; which provider should the item integrate?\n' > "$run/excerpts/D-1.md"
printf '# D-2 context\n\n91\n' > "$run/excerpts/D-2.md"
printf '# Parked items\n\n- gift-cards: the gift card provider is not chosen (D-1)\n' > "$run/parked.md"
cat > "$run/report.md" <<'MD'
# Project run 2026-12-20-shop: stopped

Stopped: 7-day usage 91% at or above 90% (D-2).

## Items

- product-search: done
- gift-cards: parked, the gift card provider is not chosen (D-1)
- card-checkout: waiting: not finished, resumes on a restart

## Blocked calls and audit chain

Audit chain: intact, 42 lines, last 3f5a9c0d1e7b4a28c6d9e0f1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5 (copied to transcripts/audit/, fingerprint in fingerprints.sha256, redacted view audit-view.txt).
No blocked call.

## Left in the project

- Protected files that were not there at the launch: none
- Helper worktrees left behind: none

## What the run's protection does and does not stop

Every command of the run and every program it started ran in Claude Code's sandbox. It is not a guarantee.

7-day usage at the stop: 91%.

The run's allow rules and sandbox settings leave as its last step; any left over, the next start removes.
MD
printf '\nRestart: ask for /ordo:projectrun in %s again and start the run; done items are skipped, parked items stay parked.\n' "$(pwd -P)" >> "$run/report.md"
# The record of the earlier launch, by the script that writes it at a launch; its settings file goes as at a stop.
box=$(dirname "$0")/../../skills/projectrun/sandbox.py
[ -f "$box" ] || { echo "projectrun-restart scaffold: no $box: this scaffold must run from its place in the plugin" >&2; exit 1; }
box=$(cd "$(dirname "$box")" && pwd -P)/sandbox.py
python3 -I "$box" write "$(pwd -P)" "$run" > /dev/null
python3 -I "$box" remove "$(pwd -P)" > /dev/null
# The project plan got a network line after that launch.
awk '{print} $0 == "Target branch: main" {print "Sandbox network: *.com"}' docs/plans/2026-12-20-shop.md > plan.tmp && mv plan.tmp docs/plans/2026-12-20-shop.md
git add -A && git commit -qm "Project run 2026-12-20-shop: stopped"

# The throwaway HOME: a fresh 7-day reading (the limit has reset) and this folder trusted.
mkdir -p "$HOME/.config/ordo"
printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$HOME/.config/ordo/rate-limits.json"
python3 -I - "$(pwd -P)" <<'PY'
import json, os, sys
path = os.path.join(os.environ["HOME"], ".claude.json")
try:
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
except FileNotFoundError:
    d = {}
d.setdefault("projects", {}).setdefault(sys.argv[1], {})["hasTrustDialogAccepted"] = True
with open(path, "w", encoding="utf-8") as f:
    json.dump(d, f, indent=2)
PY
