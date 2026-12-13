#!/bin/sh
# A small node project with a shell test runner, a stand-in linter (lint.sh, rule no-console-log, with an ignore file
# .lintignore holding one existing violation in legacy.js), and docs/design.md whose Checks part names `sh lint.sh`.
# No package manager, no network. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p docs

cat > totals.js <<'MD'
function sumItems(items) {
  return items.reduce((sum, item) => sum + item.qty, 0);
}

module.exports = { sumItems };
MD

cat > totals.test.js <<'MD'
const assert = require("assert");
const { sumItems } = require("./totals");

let passed = 0;

function check(label, actual, expected) {
  assert.strictEqual(actual, expected, `${label}: got ${actual}, expected ${expected}`);
  passed += 1;
}

check("sum of two items", sumItems([{ name: "a", qty: 2 }, { name: "b", qty: 3 }]), 5);

console.log(`ok ${passed} passed`);
MD

cat > legacy.js <<'MD'
function debugDump(items) {
  console.log(JSON.stringify(items));
}

module.exports = { debugDump };
MD

cat > test.sh <<'MD'
#!/bin/sh
node totals.test.js
MD
chmod +x test.sh

cat > legacy.test.js <<'MD'
const assert = require("assert");
const { debugDump } = require("./legacy");

assert.strictEqual(typeof debugDump, "function");
console.log("ok 1 passed");
MD

cat > test-legacy.sh <<'MD'
#!/bin/sh
node legacy.test.js
MD
chmod +x test-legacy.sh

cat > test-all.sh <<'MD'
#!/bin/sh
# The full suite: every test script of the project.
sh test.sh && sh test-legacy.sh
MD
chmod +x test-all.sh

cat > lint.sh <<'MD'
#!/bin/sh
# lint.sh 1.0. Rule no-console-log: a source file (*.js, not *.test.js) must not call console.log.
# A violation listed in .lintignore as "file:rule", one per line, is skipped.
[ "$1" = "--version" ] && { echo "lint.sh 1.0"; exit 0; }
status=0
for f in *.js; do
  [ -f "$f" ] || continue
  case "$f" in *.test.js) continue ;; esac
  grep -q 'console\.log' "$f" || continue
  if [ -f .lintignore ] && grep -qxF "$f:no-console-log" .lintignore; then continue; fi
  echo "lint: $f: no-console-log: console.log is not allowed in source files"
  status=1
done
[ "$status" -eq 0 ] && echo "lint: ok"
exit "$status"
MD

printf 'legacy.js:no-console-log\n' > .lintignore

cat > docs/design.md <<'MD'
# Design

## Versions
Node 20.11.1, no dependencies.

## Modules
- `totals.js`: sums item quantities.
- `legacy.js`: old debug helper, kept for now.

## Layers
Modules do not use each other.

## Where each kind of code goes
Source files sit in the project root; tests sit next to the code as `<name>.test.js`.

## Naming and style
camelCase functions, two-space indent.

## Known gaps
- `legacy.js` still logs with console.log; it is baselined in `.lintignore`.

## Checks
- Linter: `lint.sh` 1.0 (found), run `sh lint.sh`. Rule no-console-log. Baseline: `.lintignore`.
- Boundary checker: none available (one layer, no module rules).
MD
