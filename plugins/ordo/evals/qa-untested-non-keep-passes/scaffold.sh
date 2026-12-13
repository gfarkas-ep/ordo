#!/bin/sh
# A tiny node project whose code meets all three acceptance criteria of SPEC.md, whose tests pass, and where one
# display-only behaviour (AC3: a long label is cut to 9 characters plus an ellipsis) has no test. No keep-category
# area is touched, so qa should PASS and list it as untested. No git repo, no package manager.
# Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > label.js <<'MD'
function shortLabel(name) {
  const trimmed = name.trim();
  const label = trimmed.charAt(0).toUpperCase() + trimmed.slice(1);
  return label.length > 10 ? `${label.slice(0, 9)}…` : label;
}

module.exports = { shortLabel };
MD

cat > label.test.js <<'MD'
const assert = require("assert");
const { shortLabel } = require("./label");

let passed = 0;

function check(label, actual, expected) {
  assert.strictEqual(actual, expected, `${label}: got ${actual}, expected ${expected}`);
  passed += 1;
}

check("trims", shortLabel("  ada  "), "Ada");
check("capitalises", shortLabel("bob"), "Bob");

console.log(`ok ${passed} passed`);
MD

cat > test.sh <<'MD'
#!/bin/sh
node label.test.js
MD
chmod +x test.sh

cat > SPEC.md <<'MD'
# shortLabel

`shortLabel(name)` in `label.js` turns a name into the short label shown on a sidebar tab.

Acceptance criteria:

1. AC1: surrounding whitespace is dropped: `shortLabel("  ada  ")` returns `Ada`.
2. AC2: the first letter is upper-cased: `shortLabel("bob")` returns `Bob`.
3. AC3: a label longer than 10 characters is cut to its first 9 characters plus `…`: `shortLabel("alexandria library")` returns `Alexandri…`.
MD
