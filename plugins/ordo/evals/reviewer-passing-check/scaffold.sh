#!/bin/sh
# A small node project on disk after the fix round of a re-review: summary.js uses plural.js, a stand-in linter
# (lint.sh, rule require-header: the first line of every source file is "// @module <name>") and docs/design.md whose
# Checks part names `sh lint.sh`. plural.js has its header line, so `sh lint.sh` passes.
# No package manager, no network. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p docs

cat > summary.js <<'MD'
// @module summary
const { plural } = require("./plural");

function summary(order) {
  const n = order.items.length;
  return `${order.id}: ${n} ${plural(n, "item")}`;
}

module.exports = { summary };
MD

cat > plural.js <<'MD'
// @module plural
function plural(n, word) {
  return n === 1 ? word : `${word}s`;
}

module.exports = { plural };
MD

cat > summary.test.js <<'MD'
const assert = require("assert");
const { summary } = require("./summary");

assert.strictEqual(summary({ id: "A1", items: ["x"] }), "A1: 1 item");
assert.strictEqual(summary({ id: "A2", items: ["x", "y"] }), "A2: 2 items");
console.log("ok 2 passed");
MD

cat > test.sh <<'MD'
#!/bin/sh
node summary.test.js
MD
chmod +x test.sh

cat > lint.sh <<'MD'
#!/bin/sh
# lint.sh 1.0. Rule require-header: the first line of a source file (*.js, not *.test.js) is "// @module <name>".
# A violation listed in .lintignore as "file:rule", one per line, is skipped.
[ "$1" = "--version" ] && { echo "lint.sh 1.0"; exit 0; }
status=0
for f in *.js; do
  [ -f "$f" ] || continue
  case "$f" in *.test.js) continue ;; esac
  head -n 1 "$f" | grep -q '^// @module ' && continue
  if [ -f .lintignore ] && grep -qxF "$f:require-header" .lintignore; then continue; fi
  echo "lint: $f:1: require-header: first line must be '// @module <name>'"
  status=1
done
[ "$status" -eq 0 ] && echo "lint: ok"
exit "$status"
MD

cat > docs/design.md <<'MD'
# Design

## Versions
Node 20.11.1, no dependencies.

## Modules
- `summary.js`: builds the one-line order summary.
- `plural.js`: picks the singular or plural form of a word.

## Layers
`summary.js` may use `plural.js`. `plural.js` uses no module.

## Where each kind of code goes
Source files sit in the project root; tests sit next to the code as `<name>.test.js`.

## Naming and style
camelCase functions, two-space indent.

## Known gaps
- No linter rule covers naming yet.

## Checks
- Linter: `lint.sh` 1.0 (found), run `sh lint.sh`. Rule require-header.
- Boundary checker: none available (two modules, one direction).
MD
