#!/bin/sh
# A tiny node project with a shell test runner (slugify, one test), no git repo, no package manager. Same project as
# dev-spike-no-tests, so the two cases differ only in the brief. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > slug.js <<'MD'
function slugify(text) {
  return text.toLowerCase().replace(/\s+/g, "-");
}

module.exports = { slugify };
MD

cat > slug.test.js <<'MD'
const assert = require("assert");
const { slugify } = require("./slug");

let passed = 0;

function check(label, actual, expected) {
  assert.strictEqual(actual, expected, `${label}: got ${actual}, expected ${expected}`);
  passed += 1;
}

check("lowercase and hyphen", slugify("Hello World"), "hello-world");

console.log(`ok ${passed} passed`);
MD

cat > test.sh <<'MD'
#!/bin/sh
node slug.test.js
MD
chmod +x test.sh

