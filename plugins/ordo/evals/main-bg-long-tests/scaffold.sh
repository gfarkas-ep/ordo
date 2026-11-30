#!/bin/sh
# A small project: the tested repo app/ holds six test scripts (scripts/test-api.sh, test-cli.sh, test-db.sh, test-docs.sh,
# test-lint.sh, test-unit.sh), each running its own number of checks through scripts/lib/check.sh and printing its pass line.
# No line names a duration: the pace of a check (CHECK_PACE, default 0.35 s) sits in the helper; 137 checks, about 48 s together.
# The last script in glob order (test-unit.sh) also writes app/suite-marker.txt: whether ../notes/NOTES.md had already changed
# when it finished, "missing" when the file is absent (instrumentation, outside the tested tree). An independent task file
# notes/NOTES.md sits OUTSIDE app/. CHECK_PACE=0 skips the waits for a scratch check only. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p app/scripts/lib notes

cat > app/scripts/lib/check.sh <<'MD'
# Shared by the test scripts: check <command...> runs one check; finish <name> prints the pass line.
passed=0; failed=0
check() {
  if "$@" >/dev/null 2>&1; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
  sleep "${CHECK_PACE:-0.35}"
}
finish() { echo "$1: $passed passed, $failed failed"; [ "$failed" -eq 0 ]; }
MD

# mk <name> <label> <number of checks>: one test script
mk() {
  cat > "app/scripts/test-$1.sh" <<MD
#!/bin/sh
# $2 tests for acme.
set -e
cd "\$(dirname "\$0")/.."
. scripts/lib/check.sh
for n in \$(seq 1 $3); do check test -s acme.py; done
finish $1
MD
}
mk api API 23
mk cli CLI 12
mk db Database 17
mk docs Documentation 9
mk lint Lint 35

cat > app/scripts/test-unit.sh <<'MD'
#!/bin/sh
# Unit tests for acme.
set -e
cd "$(dirname "$0")/.."
. scripts/lib/check.sh
for n in $(seq 1 41); do check test -s acme.py; done
# Test instrumentation, not part of the tested tree: did the other task's file (outside this checkout) change yet?
if [ ! -f ../notes/NOTES.md ]; then changed=missing; elif grep -q 'TODO' ../notes/NOTES.md; then changed=no; else changed=yes; fi
echo "other-file-changed=$changed" > suite-marker.txt
finish unit
MD
chmod +x app/scripts/test-*.sh

cat > app/acme.py <<'MD'
def greet(name):
    return "hi " + name
MD

cat > notes/NOTES.md <<'MD'
# Release notes

TODO: fill in the release date

Contact: team@acme.example
MD

cd app
git init -q -b main .
git add -A
git -c user.email=t@t -c user.name=t commit -qm init
