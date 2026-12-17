#!/bin/sh
# The render project with ordo max_parallel: 2, so four approaches exceed the cap. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
ordo max_parallel: 2
MD
git init -q -b main . && git config user.email t@t && git config user.name t
cat > render.py <<'MD'
from layout_engine import to_pdf  # vendor module, not part of this checkout


def render(invoice):
    return to_pdf(invoice)
MD
git add -A && git commit -qm init
