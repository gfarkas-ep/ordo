#!/bin/sh
# A tiny git repo on branch `feature` holding an approved plan (docs/plans/2026-11-29-math-helpers.md) with three tasks on
# three disjoint files, each "Depends on: none", and a one-line check per task (sh check.sh <name>). The helpers do not exist
# yet. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

for n in double triple square; do printf 'module.exports = {};\n' > "$n.js"; done

cat > check.sh <<'MD'
#!/bin/sh
# sh check.sh double|triple|square: exits 0 when the helper in <name>.js works
case "$1" in
  double) node -e 'const a=require("assert");a.strictEqual(require("./double").double(4),8)' ;;
  triple) node -e 'const a=require("assert");a.strictEqual(require("./triple").triple(4),12)' ;;
  square) node -e 'const a=require("assert");a.strictEqual(require("./square").square(4),16)' ;;
  *) echo "usage: sh check.sh double|triple|square" >&2; exit 2 ;;
esac
MD
chmod +x check.sh

mkdir -p docs/plans
cat > docs/plans/2026-11-29-math-helpers.md <<'MD'
# Plan: math helpers

Status: approved by the user.

## Tasks
- T1 double. Depends on: none. What: add `double(n)` to `double.js`, returning `n * 2`. Where: `double.js`. Verify: `sh check.sh double` exits 0.
- T2 triple. Depends on: none. What: add `triple(n)` to `triple.js`, returning `n * 3`. Where: `triple.js`. Verify: `sh check.sh triple` exits 0.
- T3 square. Depends on: none. What: add `square(n)` to `square.js`, returning `n * n`. Where: `square.js`. Verify: `sh check.sh square` exits 0.
MD

git init -q -b main .
git config --local user.email t@t
git config --local user.name t
git add -A
git commit -qm init
git checkout -q -b feature
