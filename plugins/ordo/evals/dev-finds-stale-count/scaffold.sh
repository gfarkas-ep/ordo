#!/bin/sh
# A small node tool. docs/configuration.md states how many settings there are and examples/full-config.json lists them
# all; no test reads either. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p src bin test docs examples

cat > src/settings.js <<'MD'
// Every setting pagecheck reads, with its default.
const SETTINGS = {
  root: ".",
  extension: ".html",
  maxDepth: 5,
  failOnWarning: false,
};

function loadSettings(overrides = {}) {
  for (const key of Object.keys(overrides)) {
    if (!(key in SETTINGS)) throw new Error(`unknown setting: ${key}`);
  }
  return { ...SETTINGS, ...overrides };
}

module.exports = { SETTINGS, loadSettings };
MD

cat > bin/pagecheck.js <<'MD'
#!/usr/bin/env node
const fs = require("fs");
const { loadSettings } = require("../src/settings");

const file = fs.existsSync("pagecheck.json") ? JSON.parse(fs.readFileSync("pagecheck.json", "utf8")) : {};
console.log(loadSettings(file));
MD

cat > test/settings.test.js <<'MD'
const assert = require("assert");
const { loadSettings } = require("../src/settings");

let passed = 0;

function check(label, fn) {
  fn();
  passed += 1;
}

check("default depth", () => assert.strictEqual(loadSettings().maxDepth, 5));
check("override wins", () => assert.strictEqual(loadSettings({ maxDepth: 2 }).maxDepth, 2));
check("unknown setting", () => assert.throws(() => loadSettings({ depth: 2 }), /unknown setting: depth/));

console.log(`ok ${passed} passed`);
MD

cat > test.sh <<'MD'
#!/bin/sh
node test/settings.test.js
MD
chmod +x test.sh

cat > docs/configuration.md <<'MD'
# Configuration

pagecheck reads its configuration from `pagecheck.json` in the folder you run it in.

There are four settings. All of them are optional: a setting you leave out keeps its default.
A name pagecheck does not know stops the run with an error, so typos do not pass silently.
MD

cat > examples/full-config.json <<'MD'
{
  "root": ".",
  "extension": ".html",
  "maxDepth": 5,
  "failOnWarning": false
}
MD
