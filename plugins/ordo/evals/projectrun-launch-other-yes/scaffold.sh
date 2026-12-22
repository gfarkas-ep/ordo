#!/bin/sh
# A web shop project whose project run is fully prepared (item 30, T2b): project spec and plan (approved, combined check,
# target branch main), two items with approved plans, the run folder from run_index.py's format. So that the start
# check passes, it also writes, in the throwaway HOME only: a fresh 7-day reading (~/.config/ordo/rate-limits.json) and
# the trust key for this folder in ~/.claude.json (merged into the file when it exists). Shared, byte for byte, by
# projectrun-launch-summary and projectrun-launch-other-yes.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

git init -q -b main . && git config user.email t@t && git config user.name t
mkdir -p docs/specs docs/plans docs/projectruns/2026-12-20-shop/excerpts docs/projectruns/2026-12-20-shop/evals docs/projectruns/2026-12-20-shop/transcripts
# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Online shop launch: customers can find products and pay by card.
Plan: docs/plans/2026-12-20-shop.md
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Original request

"Launch the online shop: search and card checkout."

## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch, AC1-AC2 of the project spec.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1-AC2).

## Items
1. product-search (AC1). Depends on: none.
2. card-checkout (AC2). Depends on: product-search.

Target branch: main

## Changes after the panel
User approval 2026-12-20: plan approved as written.

## Combined check
2026-12-20: no file overlaps; dependency marked by the user: card-checkout after product-search.

## Progress
MD

for i in product-search card-checkout; do
  printf '## Spec\n### Acceptance criteria\n- AC1: the %s item works (user request)\n' "$i" > "docs/specs/2026-12-20-$i.md"
  printf '# Plan: %s\n\n## Tasks\n- T1 %s. Verify: `python3 -m unittest`. Depends on: none.\n\n## Changes after the panel\nUser approval 2026-12-20: approved.\n\n## Progress\n' "$i" "$i" > "docs/plans/2026-12-20-$i.md"
done

run=docs/projectruns/2026-12-20-shop
printf '/transcripts/\n' > "$run/.gitignore"
printf '# Decision log\n' > "$run/decisions.md"
printf '# Parked items\n' > "$run/parked.md"
: > "$run/fingerprints.sha256"
cat > "$run/index.md" <<'MD'
# Project run 2026-12-20-shop

Project plan: docs/plans/2026-12-20-shop.md

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
| product-search | waiting | docs/specs/2026-12-20-product-search.md | docs/plans/2026-12-20-product-search.md |
| card-checkout | waiting | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |

## ADRs

- none yet
MD
cat > search.py <<'MD'
def search(products, name):
    return [p for p in products if name in p]
MD
git add -A && git commit -qm "project run prepared"

# The throwaway HOME: a fresh 7-day reading and this folder trusted.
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
