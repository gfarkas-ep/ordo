#!/bin/sh
# A single-job Python module (unit conversions) of exactly 990 lines, built by a loop, plus a tiny test script that
# passes. A ten-function addition would take units.py past 1,000 lines. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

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
