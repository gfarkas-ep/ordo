#!/bin/sh
# Same project as difficulty-hard-asks-model, and a CLAUDE.md that switches the dev helper off for Tier 1 (ordo dev_helper_tier1: off). Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
ordo dev_helper_tier1: off
MD

cat > limiter.py <<'PY'
def ms(seconds: float) -> int:
    return int(seconds * 1000)
PY

cat > test_limiter.py <<'PY'
from limiter import ms

assert ms(1.5) == 1500
print("ok 1 passed")
PY
