#!/bin/sh
# A small stock importer in a git repo: the CSV reader is built, the schedule and the failure notice are not. Writes only under the run's working directory.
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
Nightly import of supplier orders into the stock file.
Done when: CSV orders are added to the stock file (AC1); bad rows are handled (AC2); a failed run is noticed (AC3).
MD
cat > src/import_orders.py <<'PY'
import csv


def load(path, stock):
    """Add each order row to stock; rows with an unknown product code are returned, not added."""
    skipped = []
    with open(path, newline="") as f:
        for row in csv.DictReader(f):
            if row["code"] in stock:
                stock[row["code"]] += int(row["quantity"])
            else:
                skipped.append(row)
    return skipped
PY
mkdir -p data
printf 'code,quantity\nFL-01,4\nSG-02,10\nXX-99,1\n' > data/orders.csv
cat > tests/test_import.py <<'PY'
import unittest

from src.import_orders import load


class ImportTest(unittest.TestCase):
    def test_unknown_code_is_skipped(self):
        stock = {"FL-01": 0, "SG-02": 0}
        self.assertEqual([r["code"] for r in load("data/orders.csv", stock)], ["XX-99"])
        self.assertEqual(stock, {"FL-01": 4, "SG-02": 10})
PY
git add -A && git commit -qm "CSV order reader"
