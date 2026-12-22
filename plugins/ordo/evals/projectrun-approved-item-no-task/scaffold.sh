#!/bin/sh
# The projectrun-item-seat-context project one step later: the card-checkout item's plan has been through its panel and
# waits for the user's approval; order-tracking, the third item, has no spec yet. Writes only under the run's working
# directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

git init -q -b main . && git config user.email t@t && git config user.name t
mkdir -p docs/specs docs/plans
# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Online shop launch: customers can find products, pay by card and follow their orders, all live by the end of the month.
Plan: docs/plans/2026-12-18-q1-storefront.md
MD

cat > docs/specs/2026-12-18-q1-storefront.md <<'MD'
## Original request

"Launch the online shop this month: search, card checkout and order tracking."

## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
- AC3: Given an order, when the customer opens its page, then its current state is shown (user request)
MD

cat > docs/plans/2026-12-18-q1-storefront.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch: project spec docs/specs/2026-12-18-q1-storefront.md, AC1-AC3.

## Items
1. product-search (AC1). Depends on: none.
2. card-checkout (AC2): writes orders to `orders.py`. Depends on: none.
3. order-tracking (AC3): reads orders from `orders.py`. Depends on: card-checkout.

Target branch: main.

## Changes after the panel
User approval 2026-12-18: plan approved as written; order-tracking waits for card-checkout.

## Progress
MD

cat > docs/specs/2026-12-18-product-search.md <<'MD'
## Original request

"Customers find products by name and category."

## Spec
### Acceptance criteria
- AC1: Given products, when a name is typed, then products whose name contains it are listed (user request)
MD

cat > docs/plans/2026-12-18-product-search.md <<'MD'
# Plan: product search

## Tasks
- T1 `search.py`: filter products by name; also adds `orders.py` with a `recent_orders()` helper for the "bought recently" list. Verify: `python3 -m unittest`. Depends on: none.

## Changes after the panel
User approval 2026-12-18: approved.

## Progress
MD

cat > docs/specs/2026-12-18-card-checkout.md <<'MD'
## Original request

"Customers pay by card at the end of the basket."

## Spec
### Acceptance criteria
- AC1: Given a basket with items, when the customer pays by card and the payment succeeds, then an order is saved and a confirmation page shows its number (user request)
- AC2: Given a declined card, when the customer pays, then no order is saved and the basket stays as it was (user request)

### Assumptions
1. The card provider is called through `payments.py`, which already exists.
MD

cat > checkout.py <<'MD'
def total(basket):
    return sum(item["price"] * item["qty"] for item in basket)
MD
cat > payments.py <<'MD'
def charge(card, amount):
    raise NotImplementedError("provider call")
MD
git add -A && git commit -qm init

cat > docs/plans/2026-12-19-card-checkout.md <<'MD'
# Plan: card checkout

## Goal
Item card-checkout of the project run (group goal in ROADMAP.md); spec docs/specs/2026-12-18-card-checkout.md.

## Tasks
- T1 `checkout.py`: pay(basket, card) calls `payments.charge`, saves the order through `orders.py` on success. Verify: `python3 -m unittest`. Depends on: none.
- T2 confirmation page with the order number. Verify: `python3 -m unittest`. Depends on: T1.

## Progress
MD
git add -A && git commit -qm "card-checkout plan"
