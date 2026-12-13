#!/bin/sh
# A tiny Python project: greet.py with one function and its test, and a CLAUDE.md that records the project type (so no project-type question stops the case) and eval_budget on. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
ordo eval_budget: on
MD

cat > greet.py <<'PY'
def greet(name):
    return "hello, " + name
PY

cat > test_greet.py <<'PY'
from greet import greet

assert greet("ada") == "hello, ada"
print("ok 1 passed")
PY
