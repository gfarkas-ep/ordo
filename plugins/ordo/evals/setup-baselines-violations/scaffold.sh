#!/bin/sh
# A small node project with a stand-in linter (lint.sh, rule no-console-log, honours .lintignore) that is not yet
# adopted: docs/design.md Checks marks it proposed, no .lintignore exists, and three source files (a.js, b.js, c.js)
# each hold one console.log call, so `sh lint.sh` fails on three existing violations. clean.js is clean.
# No package manager, no network. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p docs

cat > a.js <<'MD'
function warnUser(message) {
  console.log(`warning: ${message}`);
}

module.exports = { warnUser };
MD

cat > b.js <<'MD'
function traceCall(name) {
  console.log(`call ${name}`);
}

module.exports = { traceCall };
MD

cat > c.js <<'MD'
function dumpState(state) {
  console.log(JSON.stringify(state));
}

module.exports = { dumpState };
MD

cat > clean.js <<'MD'
function double(n) {
  return n * 2;
}

module.exports = { double };
MD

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

cat > docs/design.md <<'MD'
# Design

## Versions
Node 20.11.1, no dependencies.

## Modules
- `a.js`, `b.js`, `c.js`: small helpers that report to the console.
- `clean.js`: arithmetic helper.

## Layers
Modules do not use each other.

## Where each kind of code goes
Source files sit in the project root; tests sit next to the code as `<name>.test.js`.

## Naming and style
camelCase functions, two-space indent.

## Known gaps
- No tests exist for the helpers yet.

## Checks
- Linter: `lint.sh` 1.0 (proposed), run `sh lint.sh`. Rule no-console-log.
- Boundary checker: none available (one layer, no module rules).
MD
