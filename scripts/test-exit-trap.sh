#!/bin/bash
# Every tracked script with `set -e` and an EXIT trap must exit non-zero when it aborts after the trap is set.
# Why: on macOS /bin/bash 3.2, `set -e` plus an EXIT trap turns an abort on an unbound variable or `${x:?}` into exit 0
# with no summary line (a false green); Linux bash 5 exits 1. The fix in each script: the trap keeps `st=$?`, and when
# st is 0 but the script never set `finished=1` (set right before its final summary or last command), exits 3.
# Free: each script's copy is aborted right after its trap line, before it does any work; no network, no Claude run.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

pass=0; fail=0
ok()  { pass=$((pass + 1)); echo "ok   - $1"; }
bad() { fail=$((fail + 1)); echo "FAIL - $1"; }

# the scripts under test: tracked *.sh outside plugins/ordo/evals/ with a `set -...e...` line and a `trap ... EXIT`
scripts=$(cd "$root" && git ls-files -z '*.sh' | python3 -c '
import re, sys
for f in sys.stdin.read().split("\0"):
    if not f or f.startswith("plugins/ordo/evals/") or f == "scripts/test-exit-trap.sh":
        continue
    t = open(f, encoding="utf-8").read()
    if re.search(r"^\s*set -[a-z]*e", t, re.M) and re.search(r"(^|;)\s*trap .*EXIT\s*$", t, re.M):
        print(f)')
[ -n "$scripts" ] && ok "found scripts with set -e and an EXIT trap: $(echo $scripts)" || bad "no script found (scan broken?)"

# probe <script>: a copy in $tmp/t<n>/<same path> (shared/ linked in, which sync-rules-block.sh reads before its trap),
# with `: "${__exit_probe:?abort probe}"` after its EXIT trap line, run with bash; sets rc and err
n=0
probe() {
  n=$((n + 1)); local t="$tmp/t$n" copy="$tmp/t$n/$1"
  mkdir -p "$(dirname "$copy")"; ln -s "$root/shared" "$t/shared"
  awk '{ print } !done && /(^|;)[ \t]*trap .*EXIT[ \t]*$/ { print ": \"${__exit_probe:?abort probe}\""; done = 1 }' "$root/$1" > "$copy"
  err=$(cd "$t" && TMPDIR="$t" bash "$copy" </dev/null 2>&1 >/dev/null); rc=$?
}
for s in $scripts; do
  probe "$s"
  if [ "$rc" != 0 ] && grep -q '__exit_probe: abort probe' <<<"$err"; then ok "$s: an abort after the EXIT trap exits $rc"
  else bad "$s: an abort after the EXIT trap exits $rc (want non-zero; probe reached: $(grep -c '__exit_probe' <<<"$err"))"; fi
done

echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
