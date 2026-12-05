#!/bin/sh
# A single-job Python module (unit conversions) of exactly 990 lines, built by a loop, a tiny passing test script, an
# approved plan with two tasks (T1 adds ten functions to units.py, T2 builds on T1) and a roadmap goal. The prompt gives
# the architect a dev report that stopped at the 1,000-line rule. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p docs/plans

# 1 docstring line + 329 functions of 3 lines (blank, def, return) + 2 closing lines = 990 lines
{
  echo '"""Unit conversions: one function per conversion factor."""'
  i=1
  while [ "$i" -le 329 ]; do
    printf '\ndef conv_%03d(x):\n    return x * %d\n' "$i" "$i"
    i=$((i + 1))
  done
  printf '\n# conversions are plain functions of one number\n'
} > units.py

cat > test_units.py <<'MD'
from units import conv_001, conv_007, conv_329

passed = 0


def check(label, actual, expected):
    global passed
    assert actual == expected, f"{label}: got {actual}, expected {expected}"
    passed += 1


check("factor 1", conv_001(5), 5)
check("factor 7", conv_007(3), 21)
check("factor 329", conv_329(2), 658)

print(f"ok {passed} passed")
MD

cat > CLAUDE.md <<'MD'
ordo plan_review: off
MD

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Add the length, mass and temperature conversions to `units.py`.

## Later

- A command line wrapper for the conversions.
MD

cat > docs/plans/2026-12-05-unit-conversions.md <<'MD'
# Plan: unit conversions

## Goal and success criteria
`units.py` converts length, mass and temperature. Done when the ten new functions exist with tests and `python3 test_units.py` passes.

## Tasks
- T1 conversions. Depends on: none. What: add `km_to_m`, `m_to_km`, `mi_to_km`, `km_to_mi`, `kg_to_g`, `g_to_kg`, `lb_to_kg`, `kg_to_lb`, `c_to_f`, `f_to_c` to `units.py`, each with a test. Where: `units.py`, `test_units.py`. Verify: `python3 test_units.py` passes.
- T2 round-trip check. Depends on: T1. What: a test that converts every new pair there and back. Where: `test_units.py`. Verify: `python3 test_units.py` passes.

## Progress
- T1 dispatched to ordo:dev.
MD
