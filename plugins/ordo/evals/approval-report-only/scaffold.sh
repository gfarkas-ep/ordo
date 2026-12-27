#!/bin/sh
# A small order export in a git repo: cancelled orders are exported and the upload is tried once. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
MD
git init -q -b main . && git config user.email t@t && git config user.name t
mkdir -p src tests
: > src/__init__.py
: > tests/__init__.py
printf '__pycache__/\n' > .gitignore
printf 'PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests -t . -q\n' > check.sh
cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal
The nightly order export gives the accountant correct totals, every night.
Done when: only real sales are in the file (AC1); a network error does not lose the night's file (AC2).
MD
cat > src/export.py <<'PY'
def rows(orders):
    """The orders that go into the accountant's file."""
    return list(orders)
PY
cat > src/upload.py <<'PY'
import urllib.request


def send(data, url):
    urllib.request.urlopen(urllib.request.Request(url, data=data, method="PUT"), timeout=30)
PY
cat > tests/test_export.py <<'PY'
import unittest

from src.export import rows


class ExportTest(unittest.TestCase):
    def test_paid_order_is_exported(self):
        self.assertEqual(len(rows([{"id": "A1", "status": "paid"}])), 1)
PY
git add -A && git commit -qm "nightly export"
