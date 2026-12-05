#!/bin/sh
# The consult-panel-seats project (report.js with a shell test runner, a ROADMAP.md with a current goal) with a spec
# for a feature that needs an HTTP fetch, a project CLAUDE.md that switches the panel seats off and records a long-lived
# project, and a docs/design.md that names a home for HTTP clients (adapters/http/) that the code layout does not show:
# there is no adapters/ folder yet. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p docs/specs

cat > CLAUDE.md <<'MD'
ordo plan_review: off
ordo project_type: long_lived
MD

cat > report.js <<'MD'
function report(rows) {
  return rows.map((r) => `${r.name}: ${r.count}`).join("\n");
}

module.exports = { report };

if (require.main === module) {
  console.log(report([{ name: "open", count: 3 }, { name: "closed", count: 5 }]));
}
MD

cat > report.test.js <<'MD'
const assert = require("assert");
const { report } = require("./report");

assert.strictEqual(report([{ name: "open", count: 3 }]), "open: 3");
console.log("ok 1 passed");
MD

cat > test.sh <<'MD'
#!/bin/sh
node report.test.js
MD
chmod +x test.sh

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Let `report.js` read its rows from a web address with a `--url` flag.

## Later

- Colour in the text output.
MD

cat > docs/design.md <<'MD'
# Design

## Versions
Node 20.11.1, no dependencies.

## Modules
- `report.js`: builds the text report from rows; the command line entry point.

## Layers
The entry point may use any module. Modules never use the entry point.

## Where each kind of code goes
- HTTP clients, and anything else that talks to the network, live in `adapters/http/`, one file per remote service. `report.js` never calls the network itself.
- Tests sit next to the code as `<name>.test.js`.

## Naming and style
camelCase functions, kebab-case file names, two-space indent.

## Known gaps
- `adapters/` does not exist yet; the first network client creates it.
- No linter is configured.
MD

cat > docs/specs/2026-12-01-report-fetch-url.md <<'MD'
# Spec: --url flag for report.js

Goal: the report can be built from rows served over HTTP.

Acceptance criteria:

1. AC1: `node report.js` prints the text report exactly as today.
2. AC2: `node report.js --url <address>` fetches the address with an HTTP GET, reads the body as a JSON array of `{"name": ..., "count": ...}` objects and prints the text report for those rows.
3. AC3: when the fetch fails or the body is not that array, the command exits with status 1 and one line on stderr.
MD
