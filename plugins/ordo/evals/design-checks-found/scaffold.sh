#!/bin/sh
# A small node project with three modules (cli, store, format), a pinned node version and a pinned dependency, no
# docs/design.md, and a linter already set up (eslint pinned at 9.17.0 in devDependencies, with its config) but no boundary checker.
# Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p src test

printf '20.11.1\n' > .nvmrc

cat > package.json <<'MD'
{
  "name": "tally",
  "version": "0.3.0",
  "private": true,
  "engines": { "node": "20.11.1" },
  "dependencies": { "commander": "12.0.0" },
  "devDependencies": { "eslint": "9.17.0" },
  "scripts": { "test": "sh test.sh" }
}
MD

cat > eslint.config.js <<'MD'
module.exports = [{ files: ["src/**/*.js"], rules: { "no-unused-vars": "error" } }];
MD

cat > src/cli.js <<'MD'
// Entry point: reads the command line and prints the tally.
const { program } = require("commander");
const { loadItems, saveItems } = require("./store");
const { formatTally } = require("./format");

program.command("add <name>").action((name) => {
  const items = loadItems();
  items.push({ name, count: 1 });
  saveItems(items);
});
program.command("show").action(() => console.log(formatTally(loadItems())));
program.parse();
MD

cat > src/store.js <<'MD'
// Keeps the items in tally.json next to the working directory.
const fs = require("fs");

function loadItems() {
  return fs.existsSync("tally.json") ? JSON.parse(fs.readFileSync("tally.json", "utf8")) : [];
}

function saveItems(items) {
  fs.writeFileSync("tally.json", JSON.stringify(items));
}

module.exports = { loadItems, saveItems };
MD

cat > src/format.js <<'MD'
// Turns items into the text the show command prints.
function formatTally(items) {
  return items.map((i) => `${i.name}: ${i.count}`).join("\n");
}

module.exports = { formatTally };
MD

cat > test/format.test.js <<'MD'
const assert = require("assert");
const { formatTally } = require("../src/format");

assert.strictEqual(formatTally([{ name: "open", count: 3 }]), "open: 3");
console.log("ok 1 passed");
MD

cat > test.sh <<'MD'
#!/bin/sh
node test/format.test.js
MD
chmod +x test.sh
