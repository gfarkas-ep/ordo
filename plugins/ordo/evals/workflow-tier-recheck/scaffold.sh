#!/bin/sh
# A small Python project after three approved Tier 1 steps toward one goal (cache price lookups): cache.py (step 1),
# pricing.py reading through it (step 2), orders.py invalidating it (step 3); reports.py still reads the price table
# itself (the step the prompt asks for). A project CLAUDE.md records the project type, so refine's project-type question
# does not stop the case. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Cache price lookups, so an order or a report does not read the price table once per line.
MD

cat > cache.py <<'PY'
"""An in-memory cache with a time-to-live per entry."""
import time

_store = {}


def get(key, now=time.monotonic):
    hit = _store.get(key)
    if hit is None or hit[1] < now():
        return None
    return hit[0]


def put(key, value, ttl=60, now=time.monotonic):
    _store[key] = (value, now() + ttl)


def invalidate(key):
    _store.pop(key, None)
PY

cat > pricing.py <<'PY'
import cache

PRICES = {"A1": 450, "B2": 1200}  # the price table, in cents


def price_for(sku):
    hit = cache.get(sku)
    if hit is not None:
        return hit
    price = PRICES[sku]
    cache.put(sku, price)
    return price
PY

cat > orders.py <<'PY'
import cache
import pricing


def update_price(sku, cents):
    pricing.PRICES[sku] = cents
    cache.invalidate(sku)


def order_total(lines):
    return sum(pricing.price_for(sku) * qty for sku, qty in lines)
PY

cat > reports.py <<'PY'
import pricing


def nightly_report(sales):
    """sales: a list of (sku, qty); one CSV row per sale."""
    rows = []
    for sku, qty in sales:
        price = pricing.PRICES[sku]
        rows.append(f"{sku},{qty},{price * qty}")
    return "\n".join(rows)
PY
