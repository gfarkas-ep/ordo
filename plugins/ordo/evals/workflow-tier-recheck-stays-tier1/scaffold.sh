#!/bin/sh
# A one-module Python project after three approved Tier 1 steps toward one goal (a cache module): cache.py with get, put
# with a time-to-live, and invalidate; no clear yet (the step the prompt asks for). A project CLAUDE.md records the
# project type, so no project-type question stops the case. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

A small in-memory cache module, `cache.py`, that other code can use later.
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
