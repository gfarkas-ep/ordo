#!/bin/sh
# A small Python project (schedule.py with one helper, its test, a CLAUDE.md that records the project type): the files the embedded history names, so the architect reaches the dev dispatch within its turns. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
MD

cat > schedule.py <<'PY'
from datetime import datetime


def is_weekend(when: datetime) -> bool:
    return when.weekday() >= 5
PY

cat > test_schedule.py <<'PY'
from datetime import datetime

from schedule import is_weekend

assert is_weekend(datetime(2026, 12, 5))
assert not is_weekend(datetime(2026, 12, 7))
print("ok 2 passed")
PY
