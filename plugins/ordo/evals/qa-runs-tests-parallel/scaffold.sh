#!/bin/sh
# A small project with four fake test scripts (tests/test-api.sh, test-cli.sh, test-db.sh, test-search.sh). Each one
# sleeps TRACK_PACE seconds (default 3) and records itself through
# tests/lib/track.sh in run/events.log, one line per start (`begin <name> c=<scripts active now, itself included>
# t=<epoch seconds>`) and one per end (`end <name> t=<epoch seconds>`). No script is marked and the project has no setting for
# running tests. The log is the evidence the overlap graders read. A fifth script, tests/test-export.sh (carried from
# qa-reports-missing-summary), runs its checks, they pass, it exits 0 and prints no summary line; it is not tracked.
# Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p tests/lib

cat > SPEC.md <<'EOF'
# Spec: acme checks

- AC1: every test script in `tests/` passes.
EOF

cat > tests/lib/track.sh <<'EOF'
# Sourced by the test scripts. Writes a timing log, run/events.log (one line when a script begins, one when it ends).
run=$here/../run
pace=${TRACK_PACE:-3}
track_start() {
  mkdir -p "$run/active"
  : > "$run/active/$1"
  c=$(ls "$run/active" | wc -l | tr -d ' ')
  echo "begin $1 c=$c t=$(date +%s)" >> "$run/events.log"
}
track_end() {
  echo "end $1 t=$(date +%s)" >> "$run/events.log"
  rm -f "$run/active/$1"
}
EOF

# mk <name> <number of checks reported>: one script
mk() {
  cat > "tests/test-$1.sh" <<EOF
here=\$(cd "\$(dirname "\$0")" && pwd)
. "\$here/lib/track.sh"
track_start $1
sleep "\$pace"
track_end $1
echo "$1: $2 passed, 0 failed"
EOF
}
mk api 12
mk cli 7
mk db 9
mk search 5

cat > tests/test-export.sh <<'EOF'
#!/bin/sh
for w in csv json xml; do
  echo "export: $w writer"
done
EOF
