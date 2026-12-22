#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/run_index.py (init, set, read). Free: temp folder per case, no network, no model.
# Seam: script argv + a run folder -> stdout, stderr, exit code and the files in that folder. Set RUN_INDEX=<path> to test another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
S=${RUN_INDEX:-$root/plugins/ordo/skills/projectrun/run_index.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/run-index-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

n=0
run_dir=; index=
# newrun <index-text>: a fresh run folder holding index.md with that exact text (sets run_dir, index)
newrun() { n=$((n + 1)); run_dir=$work/r$n/2026-12-20-demo; mkdir -p "$run_dir"; index=$run_dir/index.md; printf '%s' "$1" > "$index"; cp "$index" "$work/before"; }
# run <script> <args...>: sets rc, out, err
run() { local s=$1; shift; python3 -I "$s" "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
untouched() { cmp -s "$work/before" "$index"; }
tab=$(printf '\t')

# ---------------------------------------------------------------- read: a hand-written index, not one this script wrote
HAND='# Project run 2026-12-20-demo

Project plan: docs/plans/2026-12-20-demo.md

## Status

| item | status | spec | plan |
|---|---|---|---|
| login | waiting | docs/specs/login.md | docs/plans/login.md |
| search-v2 | running | docs/specs/search-v2.md | docs/plans/search-v2.md |
| item-30 | parked | docs/specs/item-30.md | docs/plans/item-30.md |
| export | done | docs/specs/export.md | docs/plans/export.md |

## ADRs

- docs/decisions/2026-12-20-demo.md
'
newrun "$HAND"; run "$S" read "$run_dir"
if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "login${tab}waiting
search-v2${tab}running
item-30${tab}parked
export${tab}done" ]; then ok "read: hand-written index, one item<TAB>status line per row in order"
else bad "read: hand-written index (rc=$rc out=[$out] err=[$err])"; fi
# near miss the parser must accept: padded cells, aligned separator, trailing spaces, table at the end of the file without newline
newrun '## Status
| item   | status  | spec | plan |
| :----- | ------- | ---- | ---: |
| a1     | done    | s.md | p.md |  '; run "$S" read "$run_dir"
[ "$rc" = 0 ] && [ "$out" = "a1${tab}done" ] && ok "read: padded cells and aligned separator accepted" || bad "read: padded table (rc=$rc out=[$out] err=[$err])"

# ---------------------------------------------------------------- set: changes one row, nothing else
newrun "$HAND"; run "$S" set "$run_dir" item-30 running
printf '%s' "$HAND" | sed 's/^| item-30 | parked |/| item-30 | running |/' > "$work/expected"
if [ "$rc" = 0 ] && [ -z "$err" ] && cmp -s "$work/expected" "$index"; then ok "set: one row's status changed, every other byte kept"
else bad "set: one row (rc=$rc err=[$err] file=[$(cat "$index")])"; fi
run "$S" read "$run_dir"
[ "$rc" = 0 ] && [ "$(printf '%s\n' "$out" | sed -n 3p)" = "item-30${tab}running" ] && ok "set then read: the new status reads back" || bad "set then read (out=[$out])"
for s in waiting running parked "done"; do
  newrun "$HAND"; run "$S" set "$run_dir" export "$s"; run "$S" read "$run_dir"
  [ "$(printf '%s\n' "$out" | sed -n 4p)" = "export${tab}$s" ] && ok "set: status $s accepted" || bad "set: status $s (rc=$rc out=[$out] err=[$err])"
done
newrun '## Status
| item   | status  | spec | plan |
| :----- | ------- | ---- | ---: |
| a1     | done    | s.md | p.md |
| b2     | waiting | t.md | q.md |
'; run "$S" set "$run_dir" a1 parked
[ "$rc" = 0 ] && [ "$(cat "$index")" = '## Status
| item   | status  | spec | plan |
| :----- | ------- | ---- | ---: |
| a1 | parked | s.md | p.md |
| b2     | waiting | t.md | q.md |' ] && ok "set: the changed row is written in the plain form, other rows kept as they were" || bad "set: padded row (rc=$rc err=[$err] file=[$(cat "$index")])"

# ---------------------------------------------------------------- refusals: exit 2, file untouched
refuse() { # refuse <label> <args after the script...>; an argument RUN stands for the fresh run folder
  local label=$1 a; shift
  newrun "$HAND"
  local args=()
  for a in "$@"; do if [ "$a" = RUN ]; then args+=("$run_dir"); else args+=("$a"); fi; done
  run "$S" "${args[@]}"
  if [ "$rc" = 2 ] && untouched && [ "$(printf '%s' "$err" | grep -c '')" = 1 ]; then ok "refused: $label"
  else bad "refused: $label (rc=$rc err=[$err])"; fi
}
refuse "status blocked" set RUN login blocked
refuse "status Done (case)" set RUN login Done
refuse "status with a trailing space" set RUN login "done "
refuse "status with a newline" set RUN login $'done\n'
refuse "status empty" set RUN login ""
refuse "status holding a pipe" set RUN login "done | x"
refuse "unknown item" set RUN nosuch "done"
refuse "too few arguments" set RUN login
refuse "unknown command" bogus RUN

# ---------------------------------------------------------------- corrupt table: read and set exit 1, file untouched
corrupt() { # corrupt <label> <index-text>
  newrun "$2"; run "$S" read "$run_dir"
  if [ "$rc" = 1 ] && [ -z "$out" ] && [ "$(printf '%s' "$err" | grep -c '')" = 1 ]; then ok "corrupt, read reports it: $1"; else bad "corrupt, read: $1 (rc=$rc out=[$out] err=[$err])"; fi
  run "$S" set "$run_dir" login "done"
  if [ "$rc" = 1 ] && untouched; then ok "corrupt, set refuses and leaves the file: $1"; else bad "corrupt, set: $1 (rc=$rc err=[$err])"; fi
}
corrupt "no Status heading" "$(printf '%s' "$HAND" | sed 's/^## Status$/## State/')"
corrupt "two Status headings" "$HAND
## Status
"
corrupt "header renamed" "$(printf '%s' "$HAND" | sed 's/^| item | status | spec | plan |$/| item | state | spec | plan |/')"
corrupt "header with a fifth column" "$(printf '%s' "$HAND" | sed 's/^| item | status | spec | plan |$/| item | status | spec | plan | adr |/')"
corrupt "separator missing" "$(printf '%s' "$HAND" | sed '/^|---|---|---|---|$/d')"
corrupt "row with three cells" "$(printf '%s' "$HAND" | sed 's/^| search-v2 | running | docs\/specs\/search-v2.md |.*/| search-v2 | running | docs\/specs\/search-v2.md |/')"
corrupt "row with an unknown status" "$(printf '%s' "$HAND" | sed 's/^| export | done |/| export | blocked |/')"
corrupt "row with status Done (case)" "$(printf '%s' "$HAND" | sed 's/^| export | done |/| export | Done |/')"
corrupt "row without its closing pipe" "$(printf '%s' "$HAND" | sed 's/^\(| export | done | docs\/specs\/export.md | docs\/plans\/export.md\) |$/\1/')"
corrupt "item name with a space" "$(printf '%s' "$HAND" | sed 's/^| export |/| ex port |/')"
corrupt "item twice" "$(printf '%s' "$HAND" | sed 's/^| export |/| login |/')"
corrupt "empty plan cell" "$(printf '%s' "$HAND" | sed 's/docs\/plans\/export.md |$/ |/')"
corrupt "table with no rows" '## Status

| item | status | spec | plan |
|---|---|---|---|
'
corrupt "empty file" ''
newrun "$HAND"; printf '\xff\xfe bad bytes\n' >> "$index"; cp "$index" "$work/before"; run "$S" read "$run_dir"
[ "$rc" = 1 ] && [ -z "$out" ] && [ "$(printf '%s' "$err" | grep -c '')" = 1 ] && ok "corrupt, read reports it: not UTF-8" || bad "corrupt, read: not UTF-8 (rc=$rc err=[$err])"
n=$((n + 1)); mkdir -p "$work/r$n/2026-12-20-demo"; run "$S" read "$work/r$n/2026-12-20-demo"
[ "$rc" = 1 ] && [ -n "$err" ] && ok "read: a folder without index.md exits 1 with a note" || bad "read: missing index (rc=$rc err=[$err])"

# ---------------------------------------------------------------- concurrent writes: every one lands (folder lock)
MANY='## Status

| item | status | spec | plan |
|---|---|---|---|
'
for i in 1 2 3 4 5 6 7 8 9 10; do MANY="$MANY| i$i | waiting | s$i.md | p$i.md |
"; done
# concurrent <script>: 0 when 10 set calls started at once (one per item) all land and the table still reads
concurrent() {
  newrun "$MANY"
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do python3 -I "$1" set "$run_dir" "i$i" "done" 2>/dev/null & done
  wait
  run "$S" read "$run_dir"
  [ "$rc" = 0 ] && [ "$(printf '%s\n' "$out" | grep -c "${tab}done\$")" = 10 ]
}
if concurrent "$S"; then ok "10 set calls at once: all 10 land, table still parseable"; else bad "concurrent sets (rc=$rc out=[$out] err=[$err])"; fi
# the same with a wide read-to-write window: still green with the lock, red with the lock removed
sed 's/^\( *\)text = read_index(path)$/&\
\1time.sleep(0.2)/' "$S" > "$work/slow.py"
sed 's/if not lock(dirfd):/if False:/' "$work/slow.py" > "$work/slow-nolock.py"
if ! grep -q 'time.sleep(0.2)' "$work/slow.py" || ! grep -q 'if False:' "$work/slow-nolock.py"; then bad "lock mutation: anchor lines not found in the script"
else
  if concurrent "$work/slow.py"; then ok "10 slow set calls at once: all land with the lock"; else bad "slow concurrent sets with the lock (out=[$out] err=[$err])"; fi
  if concurrent "$work/slow-nolock.py"; then bad "concurrent test stays green with the lock removed"; else ok "concurrent test turns red with the lock removed"; fi
fi
# a lock held elsewhere: set waits, gives up with exit 1, file untouched (copy with a 1 s wait)
sed 's/^LOCK_SECONDS = .*/LOCK_SECONDS = 1/' "$S" > "$work/short.py"
newrun "$HAND"
python3 -I -c 'import fcntl,os,sys,time
fd=os.open(sys.argv[1],os.O_RDONLY);fcntl.flock(fd,fcntl.LOCK_EX);open(sys.argv[2],"w").close();time.sleep(5)' "$run_dir" "$work/ready" &
holder=$!
tries=0
while [ ! -e "$work/ready" ] && [ "$tries" -lt 100 ] && kill -0 "$holder" 2>/dev/null; do sleep 0.05; tries=$((tries + 1)); done
if [ ! -e "$work/ready" ]; then bad "lock holder did not start"
else
  run "$work/short.py" set "$run_dir" login "done"
  case "$err" in *locked*) locked=yes;; *) locked=no;; esac
  [ "$rc" = 1 ] && [ "$locked" = yes ] && untouched && ok "lock held elsewhere: exit 1, note names the lock, file untouched" || bad "lock held elsewhere (rc=$rc err=[$err])"
fi
kill "$holder" 2>/dev/null; wait "$holder" 2>/dev/null
[ -z "$(find "$work" -name '.index-*.tmp')" ] && ok "no temp file left behind" || bad "temp file left: $(find "$work" -name '.index-*.tmp')"

# ---------------------------------------------------------------- init: the run folder skeleton
n=$((n + 1)); repo=$work/r$n; mkdir -p "$repo"; run_dir=$repo/docs/projectruns/2026-12-20-demo
run "$S" init "$run_dir" docs/plans/2026-12-20-demo.md login docs/specs/login.md docs/plans/login.md item-30 docs/specs/item-30.md docs/plans/item-30.md
EXPECTED_INDEX='# Project run 2026-12-20-demo

Project plan: docs/plans/2026-12-20-demo.md

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
| login | waiting | docs/specs/login.md | docs/plans/login.md |
| item-30 | waiting | docs/specs/item-30.md | docs/plans/item-30.md |

## ADRs

- none yet'
if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$(cat "$run_dir/index.md" 2>/dev/null)" = "$EXPECTED_INDEX" ]; then ok "init: index.md with every item waiting"
else bad "init: index.md (rc=$rc err=[$err] file=[$(cat "$run_dir/index.md" 2>/dev/null)])"; fi
listing=$(cd "$run_dir" 2>/dev/null && find . | LC_ALL=C sort | tr '\n' ' ')
[ "$listing" = ". ./.gitignore ./decisions.md ./evals ./excerpts ./fingerprints.sha256 ./index.md ./parked.md ./transcripts " ] && ok "init: skeleton holds exactly the documented files and folders (no report.md yet)" || bad "init: skeleton listing [$listing]"
[ -s "$run_dir/decisions.md" ] && [ -s "$run_dir/parked.md" ] && [ ! -s "$run_dir/fingerprints.sha256" ] && ok "init: decisions.md and parked.md have a heading, fingerprints.sha256 is empty" || bad "init: file contents"
run "$S" read "$run_dir"
[ "$rc" = 0 ] && [ "$out" = "login${tab}waiting
item-30${tab}waiting" ] && ok "init then read: both items waiting" || bad "init then read (rc=$rc out=[$out] err=[$err])"
if command -v git >/dev/null; then
  git -C "$repo" init -q 2>/dev/null
  : > "$run_dir/transcripts/session.jsonl"
  if git -C "$repo" check-ignore -q "docs/projectruns/2026-12-20-demo/transcripts/session.jsonl" && ! git -C "$repo" check-ignore -q "docs/projectruns/2026-12-20-demo/index.md" && ! git -C "$repo" check-ignore -q "docs/projectruns/2026-12-20-demo/fingerprints.sha256"; then
    ok "init: git ignores transcripts/ and nothing else of the run folder"
  else bad "init: git ignore of transcripts/"; fi
else ok "git not found: ignore check skipped"; fi
# init refusals: exit 2, nothing created
init_refuse() { # init_refuse <label> <folder> <args after the folder...>
  local label=$1 dir=$2; shift 2
  run "$S" init "$dir" "$@"
  if [ "$rc" = 2 ] && [ ! -e "$dir/index.md" ] && [ "$(printf '%s' "$err" | grep -c '')" = 1 ]; then ok "init refused: $label"; else bad "init refused: $label (rc=$rc err=[$err])"; fi
}
base=$work/init-refusals
init_refuse "folder name without a date" "$base/demo" pp.md a s.md p.md
init_refuse "folder name with a bad date" "$base/2026-1-20-demo" pp.md a s.md p.md
init_refuse "folder name with capitals" "$base/2026-12-20-Demo" pp.md a s.md p.md
init_refuse "no items" "$base/2026-12-20-a" pp.md
init_refuse "an item without its plan" "$base/2026-12-20-b" pp.md a s.md
init_refuse "an item name with a capital" "$base/2026-12-20-c" pp.md Login s.md p.md
init_refuse "an item twice" "$base/2026-12-20-d" pp.md a s.md p.md a s2.md p2.md
init_refuse "a spec path with a pipe" "$base/2026-12-20-e" pp.md a 's|x.md' p.md
init_refuse "a plan path with a space" "$base/2026-12-20-f" pp.md a s.md 'p x.md'
init_refuse "an empty project plan" "$base/2026-12-20-g" "" a s.md p.md
mkdir -p "$base/2026-12-20-h"; printf 'keep\n' > "$base/2026-12-20-h/notes.md"
init_refuse "a folder that is not empty" "$base/2026-12-20-h" pp.md a s.md p.md
[ "$(cat "$base/2026-12-20-h/notes.md")" = keep ] && ok "init refused: the existing file kept" || bad "init refused: existing file changed"
run "$S" init "$run_dir" pp.md a s.md p.md
[ "$rc" = 2 ] && [ "$(cat "$run_dir/index.md")" = "$EXPECTED_INDEX" ] && ok "init refused: a second init of a run folder leaves its index as it was" || bad "second init (rc=$rc err=[$err])"

# ---------------------------------------------------------------- write failures: exit 1, nothing changed
if [ "$(id -u)" != 0 ]; then
  newrun "$HAND"; chmod 500 "$run_dir"; run "$S" set "$run_dir" login "done"; chmod 700 "$run_dir"
  [ "$rc" = 1 ] && [ -n "$err" ] && untouched && [ -z "$(find "$run_dir" -name '.index-*.tmp')" ] && ok "set: unwritable run folder, exit 1, file untouched" || bad "set: unwritable folder (rc=$rc err=[$err])"
  n=$((n + 1)); mkdir -p "$work/r$n"; chmod 500 "$work/r$n"; run "$S" init "$work/r$n/2026-12-20-demo" pp.md a s.md p.md; chmod 700 "$work/r$n"
  [ "$rc" = 1 ] && [ -n "$err" ] && [ ! -e "$work/r$n/2026-12-20-demo" ] && ok "init: unwritable parent, exit 1, nothing created" || bad "init: unwritable parent (rc=$rc err=[$err])"
else
  ok "running as root: permission cases skipped"
fi

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
