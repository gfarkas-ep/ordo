#!/bin/bash
# Tests for plugins/ordo/hooks/goal_context.py (workflow line always first, then the goal block). Free: fixture dirs + stdin only, no network, no Claude run.
# Seam: hook stdin + ROADMAP.md in a dir -> stdout, exit code, stderr. Set GOAL=<path> to test another script.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
goal=${GOAL:-$root/plugins/ordo/hooks/goal_context.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/goal-test.XXXXXX")
cleanup() {
  st=$?
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    rm -r "$work"
  fi
  [ "$st" != 0 ] || [ "${finished:-}" = 1 ] || exit 3  # bash 3.2: an abort under set -e reaches the trap with $? 0
  exit "$st"
}
trap cleanup EXIT

# fake home: the real ~/.claude/CLAUDE.md must never affect a sample
export HOME="$work/home"
mkdir -p "$HOME/.claude"
GLOBAL="$HOME/.claude/CLAUDE.md"

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }

W='ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).'
H='ordo: current goal (from ROADMAP.md). Load the ordo:goal skill before your next reply.'
T='…(truncated, see ROADMAP.md)'

# run_hook <run-dir> <stdin-text>: runs the hook with cwd=<run-dir>; sets out, err, rc
run_hook() {
  out=$(cd "$1" && printf '%s' "$2" | python3 "$goal" 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}

# check <name> <dir> <stdin> <expected-stdout>
check() {
  local name=$1 stdin=$3 want=$4
  run_hook "$work" "$stdin"
  if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$want" ]; then
    pass "$name"
  else
    fail "$name (rc=$rc err=[$err])"
    printf '  want: [%s]\n  got:  [%s]\n' "$want" "$out"
  fi
}

# fixture <name>: fresh dir $work/<name>; prints its path
fixture() { mkdir -p "$work/$1"; printf '%s' "$work/$1"; }
json_cwd() { jq -nc --arg c "$1" '{cwd: $c}'; }

d=$(fixture present)
printf '# Roadmap\n\n## Current goal\n\nShip 0.8.0.\nSecond line.\n\n## Later\nnope\n' > "$d/ROADMAP.md"
check "section present" "$d" "$(json_cwd "$d")" "$W
$H
Ship 0.8.0.
Second line."

GOALMD='# Roadmap\n\n## Current goal\n\nShip 0.8.0.\nSecond line.\n\n## Later\nnope\n'
GOALOUT="$H
Ship 0.8.0.
Second line."

d=$(fixture guardoff)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo guard_hook: off\n' > "$d/CLAUDE.md"
check "ordo guard_hook: off in project CLAUDE.md is named in the switched-off line (AC6, AC38)" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: guard_hook (project CLAUDE.md)
$GOALOUT"

# AC4: all 14 switch keys: `ordo <key>: off` is named, the old plugin prefix (built in parts) is ignored
OLDP=ro; OLDP+=les
for key in guard_hook git_rules eval_budget dev_helper_tier1 dev_helper_tier2 code_review_tier1 code_review_tier2 plan_review qa_check po_acceptance_tier1 po_acceptance_tier2 stall_watch spike workflow_gate; do
  d=$(fixture "swkey_$key")
  printf "$GOALMD" > "$d/ROADMAP.md"
  printf 'ordo %s: off\n' "$key" > "$d/CLAUDE.md"
  check "ordo $key: off is named in the switched-off line" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: $key (project CLAUDE.md)
$GOALOUT"
  d=$(fixture "swold_$key")
  printf "$GOALMD" > "$d/ROADMAP.md"
  printf '%s %s: off\n' "$OLDP" "$key" > "$d/CLAUDE.md"
  check "old prefix $key: off is ignored" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"
done

# AC23: near miss, `ordo spike: on` is not named
d=$(fixture spikeon)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo spike: on\n' > "$d/CLAUDE.md"
check "near miss: ordo spike: on is not named (AC23)" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

d=$(fixture swcontrol)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo guard_hook: on\nsome prose\n' > "$d/CLAUDE.md"
check "control: only an on line, output unchanged (AC39)" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

d=$(fixture swglobal)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo plan_review: off\n' > "$GLOBAL"
check "global switch off is named with ~/.claude/CLAUDE.md" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: plan_review (~/.claude/CLAUDE.md)
$GOALOUT"

printf 'ordo plan_review: off\n' > "$GLOBAL"
d=$(fixture swprojon)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo plan_review: on\n' > "$d/CLAUDE.md"
check "project on beats global off: no line" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

printf 'ordo qa_check: off\nordo eval_budget: off\n' > "$GLOBAL"
d=$(fixture swmulti)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo code_review_tier1: off\nordo guard_hook: off\nordo qa_check: on\n- ordo git_rules: off\nordo stall_watch: off\nordo po_acceptance_tier2: off\n' > "$d/CLAUDE.md"
check "several keys in AC23 order, mixed project and global" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: guard_hook (project CLAUDE.md), eval_budget (~/.claude/CLAUDE.md), code_review_tier1 (project CLAUDE.md), po_acceptance_tier2 (project CLAUDE.md), stall_watch (project CLAUDE.md)
$GOALOUT"
rm -f "$GLOBAL"

d=$(fixture swstall)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo stall_watch: off\n' > "$d/CLAUDE.md"
check "ordo stall_watch: off in project CLAUDE.md is named in the switched-off line (AC25)" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: stall_watch (project CLAUDE.md)
$GOALOUT"

d=$(fixture swstallglobal)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo stall_watch: off\n' > "$GLOBAL"
check "global stall_watch off is named with ~/.claude/CLAUDE.md" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: stall_watch (~/.claude/CLAUDE.md)
$GOALOUT"
rm -f "$GLOBAL"

d=$(fixture swstallon)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo stall_watch: on\n' > "$d/CLAUDE.md"
check "control: stall_watch on, output unchanged" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

d=$(fixture swignored)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo nonsense_key: off\nordo qa_check: maybe\n- ordo plan_review: off\nordo Plan_Review: off\nordo plan_review: OFF\nplease set ordo plan_review: off\n' > "$d/CLAUDE.md"
check "unknown key, invalid value, bulleted and prose lines ignored" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

d=$(fixture swlast)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo qa_check: off\r\nordo qa_check: on\r\nordo plan_review: on\n  ordo plan_review: off  \nordo plan_review: maybe\n' > "$d/CLAUDE.md"
check "last valid line wins; CRLF and padding allowed; invalid value does not override" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: plan_review (project CLAUDE.md)
$GOALOUT"

printf 'ordo qa_check: off\n' > "$GLOBAL"
d=$(fixture swbadproj)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo qa_check: off\n\xff\xfe\n' > "$d/CLAUDE.md"
check "non-UTF-8 project CLAUDE.md counts as silent: global decides" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: qa_check (~/.claude/CLAUDE.md)
$GOALOUT"
rm -f "$GLOBAL"

d=$(fixture swbad)
printf "$GOALMD" > "$d/ROADMAP.md"
printf 'ordo qa_check: off\n\xff\xfe\n' > "$d/CLAUDE.md"
check "non-UTF-8 CLAUDE.md, no global: counts as on, no line" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

d=$(fixture swmissing)
printf "$GOALMD" > "$d/ROADMAP.md"
check "missing CLAUDE.md: counts as on, no line" "$d" "$(json_cwd "$d")" "$W
$GOALOUT"

d=$(fixture swnoroad)
printf 'ordo po_acceptance_tier2: off\n' > "$d/CLAUDE.md"
check "switched-off line still printed when ROADMAP.md is missing" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: po_acceptance_tier2 (project CLAUDE.md)"

d=$(fixture swnogoal)
printf '# Roadmap\n## Other\nstuff\n' > "$d/ROADMAP.md"
printf 'ordo po_acceptance_tier2: off\n' > "$d/CLAUDE.md"
check "switched-off line still printed when ROADMAP.md has no goal" "$d" "$(json_cwd "$d")" "$W
ordo: switched off: po_acceptance_tier2 (project CLAUDE.md)"

d=$(fixture swcwd)
printf 'ordo git_rules: off\n' > "$d/CLAUDE.md"
run_hook "$d" ''
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$W
ordo: switched off: git_rules (project CLAUDE.md)" ] && pass "no stdin cwd: process cwd CLAUDE.md is used" || fail "process cwd switch (rc=$rc err=[$err] out=[$out])"

# AC41: no file written, not even a .pyc from importing guard_bash
d=$(fixture nowrite)
mkdir -p "$d/hooks" "$d/proj"
cp "$goal" "$d/hooks/goal_context.py"
cp "$(dirname "$goal")/guard_bash.py" "$d/hooks/guard_bash.py"
printf 'ordo qa_check: off\n' > "$d/proj/CLAUDE.md"
before=$(cd "$d" && find . | sort)
out=$(cd "$d/proj" && printf '%s' "$(json_cwd "$d/proj")" | env -u PYTHONDONTWRITEBYTECODE python3 "$d/hooks/goal_context.py" 2>/dev/null) || true
after=$(cd "$d" && find . | sort)
case "$out" in *"switched off: qa_check"*) ;; *) fail "nowrite control: switch line missing [$out]" ;; esac
[ "$before" = "$after" ] && pass "hook writes no file (no __pycache__ next to the hook)" || fail "hook wrote files: $(diff <(echo "$before") <(echo "$after") | tr '\n' ' ')"

# HOME empty: no relative global path <cwd>/.claude/CLAUDE.md
d=$(fixture swnohome)
mkdir -p "$d/.claude"
printf 'ordo qa_check: off\n' > "$d/.claude/CLAUDE.md"
out=$(cd "$d" && printf '%s' "$(json_cwd "$d")" | HOME='' python3 "$goal" 2>"$work/err") && rc=0 || rc=$?
[ "$rc" = 0 ] && [ ! -s "$work/err" ] && [ "$out" = "$W" ] && pass "HOME empty: no global level, no switch line" || fail "HOME empty (rc=$rc out=[$out])"

d=$(fixture parent)
printf '## Current goal\nParent: ship-it\nDo the thing.\n' > "$d/ROADMAP.md"
check "Parent: line kept" "$d" "$(json_cwd "$d")" "$W
$H
Parent: ship-it
Do the thing."

# Project run (AC37): `Run:` + `Items:` in the goal section; live status from the run index (format: run-folder.md).
# Index fixtures are written by hand here, never by run_index.py.
RUNDIR=docs/projectruns/2026-12-18-shop
RUNMD="## Current goal

Shop launch: search, checkout and tracking live.
Plan: docs/plans/2026-12-18-shop.md
Run: $RUNDIR/
Items:
- Product search (spec docs/specs/2026-12-18-search.md, plan docs/plans/2026-12-18-search.md)
- Card checkout (spec docs/specs/2026-12-18-checkout.md, plan docs/plans/2026-12-18-checkout.md)
- Order tracking (spec docs/specs/2026-12-18-tracking.md, plan docs/plans/2026-12-18-tracking.md)
- Gift cards (spec docs/specs/2026-12-18-gift.mdx, plan docs/plans/2026-12-18-gift.md)

## Later
nope"
# static output: the section as today (no status)
RUNSTATIC="$H
Shop launch: search, checkout and tracking live.
Plan: docs/plans/2026-12-18-shop.md
Run: $RUNDIR/
Items:
- Product search (spec docs/specs/2026-12-18-search.md, plan docs/plans/2026-12-18-search.md)
- Card checkout (spec docs/specs/2026-12-18-checkout.md, plan docs/plans/2026-12-18-checkout.md)
- Order tracking (spec docs/specs/2026-12-18-tracking.md, plan docs/plans/2026-12-18-tracking.md)
- Gift cards (spec docs/specs/2026-12-18-gift.mdx, plan docs/plans/2026-12-18-gift.md)"
# rows in another order than ROADMAP.md, padded cells, tabs, an aligned separator, trailing spaces;
# the gift row's spec differs from the ROADMAP line (.md, not .mdx): near miss, that item gets no status
RUNINDEX='# Project run 2026-12-18-shop

Project plan: docs/plans/2026-12-18-shop.md

## Status

| item | status | spec | plan |
|:---|:---:|---:|---|
|tracking|waiting|docs/specs/2026-12-18-tracking.md|docs/plans/2026-12-18-tracking.md|
|  search  |	done	| docs/specs/2026-12-18-search.md | docs/plans/2026-12-18-search.md |
| checkout | running | docs/specs/2026-12-18-checkout.md | docs/plans/2026-12-18-checkout.md |
| gift | parked | docs/specs/2026-12-18-gift.md | docs/plans/2026-12-18-gift.md |

## ADRs

- none yet
'
# trailing spaces on the heading and the search row, added here so no editor strips them
RUNINDEX=$(printf '%s' "$RUNINDEX" | sed 's/^## Status$/## Status  /; s/search\.md |$/search.md |  /')
RUNLIVE="$H
Shop launch: search, checkout and tracking live.
Plan: docs/plans/2026-12-18-shop.md
Run: $RUNDIR/
Items:
- Product search (spec docs/specs/2026-12-18-search.md, plan docs/plans/2026-12-18-search.md): done
- Card checkout (spec docs/specs/2026-12-18-checkout.md, plan docs/plans/2026-12-18-checkout.md): running
- Order tracking (spec docs/specs/2026-12-18-tracking.md, plan docs/plans/2026-12-18-tracking.md): waiting
- Gift cards (spec docs/specs/2026-12-18-gift.mdx, plan docs/plans/2026-12-18-gift.md)"

# run_fixture <name> <index-text>: a project with RUNMD and the index under RUNDIR; prints its path
run_fixture() {
  local p
  p=$(fixture "$1")
  printf '%s\n' "$RUNMD" > "$p/ROADMAP.md"
  mkdir -p "$p/$RUNDIR"
  printf '%s' "$2" > "$p/$RUNDIR/index.md"
  printf '%s' "$p"
}

d=$(run_fixture runok "$RUNINDEX")
check "run: each item with its live status from the run index; no matching row, no status" "$d" "$(json_cwd "$d")" "$W
$RUNLIVE"

d=$(run_fixture runcrlf "$(printf '%s' "$RUNINDEX" | sed 's/$/\r/')")
check "run: CRLF run index is read" "$d" "$(json_cwd "$d")" "$W
$RUNLIVE"

# a row not in column 0 ends the table (run_index.py): the checkout row and the ones after it are not read
d=$(run_fixture runindent "$(printf '%s' "$RUNINDEX" | sed 's/^| checkout/ | checkout/')")
check "run: an indented row ends the table, its item has no status" "$d" "$(json_cwd "$d")" "$W
$(printf '%s\n' "$RUNLIVE" | sed 's/checkout.md): running$/checkout.md)/')"

# corrupt tables (each a single change to RUNINDEX): the static list, exactly as today
corrupt_case() {
  d=$(run_fixture "runbad$1" "$3")
  check "run: corrupt index ($2): static list without status" "$d" "$(json_cwd "$d")" "$W
$RUNSTATIC"
}
corrupt_case 1 "bad status" "$(printf '%s' "$RUNINDEX" | sed 's/|tracking|waiting|/|tracking|finished|/')"
corrupt_case 2 "two Status headings" "$(printf '%s' "$RUNINDEX" | sed 's/^## ADRs$/## Status/')"
corrupt_case 3 "header not in column 0" "$(printf '%s' "$RUNINDEX" | sed 's/^| item |/ | item |/')"
corrupt_case 4 "header cells out of order" "$(printf '%s' "$RUNINDEX" | sed 's/^| item | status |/| status | item |/')"
corrupt_case 5 "no separator" "$(printf '%s' "$RUNINDEX" | sed '/^|:---|/d')"
corrupt_case 6 "row with three cells" "$(printf '%s' "$RUNINDEX" | sed 's/^| gift | parked | [^|]* |/| gift | parked |/')"
corrupt_case 7 "item twice" "$(printf '%s' "$RUNINDEX" | sed 's/^| gift |/| checkout |/')"
corrupt_case 8 "bad item name" "$(printf '%s' "$RUNINDEX" | sed 's/^|tracking|/|Tracking|/')"
corrupt_case 9 "empty spec" "$(printf '%s' "$RUNINDEX" | sed 's/^| gift | parked | [^|]* |/| gift | parked | |/')"
corrupt_case 10 "no row in column 0" "$(printf '%s' "$RUNINDEX" | sed '/^| item /!s/^|\([^:]\)/ |\1/')"
corrupt_case 11 "not UTF-8" "$(printf '%s\n\377\376\n' "$RUNINDEX")"
corrupt_case 12 "no Status heading" "$(printf '%s' "$RUNINDEX" | sed 's/^## Status *$/## State/')"

d=$(run_fixture rundirindex "")
rm "$d/$RUNDIR/index.md"; mkdir "$d/$RUNDIR/index.md"
check "run: index.md is a directory: static list" "$d" "$(json_cwd "$d")" "$W
$RUNSTATIC"

if [ "$(id -u)" != 0 ]; then
  d=$(run_fixture runperm "$RUNINDEX")
  chmod 000 "$d/$RUNDIR/index.md"
  check "run: unreadable index (mode 000): static list" "$d" "$(json_cwd "$d")" "$W
$RUNSTATIC"
  chmod 644 "$d/$RUNDIR/index.md"
else
  echo "skip - unreadable index: running as root"
fi

# A `Run:` path must stay inside the project: a readable index outside it is never read.
# run_escape <name> <run-value> <want: live|static>: project at $work/<name>/proj, a valid index at $work/<name>/outside
run_escape() {
  local p=$work/$1 run=$2 out_want
  mkdir -p "$p/proj" "$p/outside"
  printf '%s' "$RUNINDEX" > "$p/outside/index.md"
  printf '%s\n' "$RUNMD" | sed "s|^Run: .*|Run: $run|" > "$p/proj/ROADMAP.md"
  if [ "$3" = live ]; then out_want=$RUNLIVE; else out_want=$RUNSTATIC; fi
  check "run: Run: $run is $3" "$p/proj" "$(json_cwd "$p/proj")" "$W
$(printf '%s\n' "$out_want" | sed "s|^Run: .*|Run: $run|")"
}
run_escape esc1 "../outside/" static
mkdir -p "$work/esc2/proj/docs"
run_escape esc2 "docs/../../outside/" static
run_escape esc3 "$work/esc3/outside/" static
mkdir -p "$work/esc4/proj/docs"
ln -s ../../outside "$work/esc4/proj/docs/run"
run_escape esc4 "docs/run/" static
mkdir -p "$work/esc5/proj/docs/run"
ln -s ../../../outside/index.md "$work/esc5/proj/docs/run/index.md"
run_escape esc5 "docs/run/" static
# near misses: an absolute path inside the project, and a symlink that stays inside it, are read
mkdir -p "$work/esc6/proj/docs/run"
printf '%s' "$RUNINDEX" > "$work/esc6/proj/docs/run/index.md"
run_escape esc6 "$work/esc6/proj/docs/run/" live
mkdir -p "$work/esc7/proj/docs/real"
printf '%s' "$RUNINDEX" > "$work/esc7/proj/docs/real/index.md"
ln -s real "$work/esc7/proj/docs/run"
run_escape esc7 "docs/run/" live

# 20 items: the list is shortened to fit 15 lines, with a pointer (to the run index, or to ROADMAP.md when it is unread)
BIGDIR=docs/projectruns/2026-12-18-big
d=$(fixture runbig)
mkdir -p "$d/$BIGDIR"
{ printf '## Current goal\nBig run.\nRun: %s/\nItems:\n' "$BIGDIR"
  for i in $(seq 1 20); do printf -- '- item-%s (spec docs/specs/i%s.md, plan docs/plans/i%s.md)\n' "$i" "$i" "$i"; done; } > "$d/ROADMAP.md"
{ printf '## Status\n\n| item | status | spec | plan |\n|---|---|---|---|\n'
  for i in $(seq 1 20); do
    s=waiting; [ "$i" -le 3 ] && s="done"; [ "$i" = 4 ] && s=running; [ "$i" = 5 ] && s=parked
    printf '| i%s | %s | docs/specs/i%s.md | docs/plans/i%s.md |\n' "$i" "$s" "$i" "$i"
  done; } > "$d/$BIGDIR/index.md"
check "run: 20 items shortened to fit 15 lines, pointer to the run index" "$d" "$(json_cwd "$d")" "$W
$H
Big run.
Run: $BIGDIR/
Items:
- item-1 (spec docs/specs/i1.md, plan docs/plans/i1.md): done
- item-2 (spec docs/specs/i2.md, plan docs/plans/i2.md): done
- item-3 (spec docs/specs/i3.md, plan docs/plans/i3.md): done
- item-4 (spec docs/specs/i4.md, plan docs/plans/i4.md): running
- item-5 (spec docs/specs/i5.md, plan docs/plans/i5.md): parked
- item-6 (spec docs/specs/i6.md, plan docs/plans/i6.md): waiting
- item-7 (spec docs/specs/i7.md, plan docs/plans/i7.md): waiting
- item-8 (spec docs/specs/i8.md, plan docs/plans/i8.md): waiting
- item-9 (spec docs/specs/i9.md, plan docs/plans/i9.md): waiting
- item-10 (spec docs/specs/i10.md, plan docs/plans/i10.md): waiting
- item-11 (spec docs/specs/i11.md, plan docs/plans/i11.md): waiting
…(9 more items, see $BIGDIR/index.md)"
rm "$d/$BIGDIR/index.md"
check "run: 20 items, no index: static list shortened, pointer to ROADMAP.md" "$d" "$(json_cwd "$d")" "$W
$H
Big run.
Run: $BIGDIR/
Items:
- item-1 (spec docs/specs/i1.md, plan docs/plans/i1.md)
- item-2 (spec docs/specs/i2.md, plan docs/plans/i2.md)
- item-3 (spec docs/specs/i3.md, plan docs/plans/i3.md)
- item-4 (spec docs/specs/i4.md, plan docs/plans/i4.md)
- item-5 (spec docs/specs/i5.md, plan docs/plans/i5.md)
- item-6 (spec docs/specs/i6.md, plan docs/plans/i6.md)
- item-7 (spec docs/specs/i7.md, plan docs/plans/i7.md)
- item-8 (spec docs/specs/i8.md, plan docs/plans/i8.md)
- item-9 (spec docs/specs/i9.md, plan docs/plans/i9.md)
- item-10 (spec docs/specs/i10.md, plan docs/plans/i10.md)
- item-11 (spec docs/specs/i11.md, plan docs/plans/i11.md)
…(9 more items, see ROADMAP.md)"

# long group goal sentence: the item list gives way to the 1200-byte cap. Bytes (newline counted): goal 1001,
# `Run: docs/projectruns/2026-12-18-long/` 39, `Items:` 7, each item with `: done` 55, the pointer 65 (… is 3 bytes).
# 1047 + 55 + 65 = 1167 fits; two items would be 1222.
LONGDIR=docs/projectruns/2026-12-18-long
g1000=$(head -c 1000 /dev/zero | tr '\0' g)
d=$(fixture runlong)
mkdir -p "$d/$LONGDIR"
{ printf '## Current goal\n%s\nRun: %s/\nItems:\n' "$g1000" "$LONGDIR"
  for i in a b c d e; do printf -- '- %s (spec docs/specs/%s.md, plan docs/plans/%s.md)\n' "$i" "$i" "$i"; done; } > "$d/ROADMAP.md"
{ printf '## Status\n\n| item | status | spec | plan |\n|---|---|---|---|\n'
  for i in a b c d e; do printf '| %s | done | docs/specs/%s.md | docs/plans/%s.md |\n' "$i" "$i" "$i"; done; } > "$d/$LONGDIR/index.md"
check "run: long goal sentence, item list shortened to the byte cap" "$d" "$(json_cwd "$d")" "$W
$H
$g1000
Run: $LONGDIR/
Items:
- a (spec docs/specs/a.md, plan docs/plans/a.md): done
…(4 more items, see $LONGDIR/index.md)"
# a goal so long that not even the pointer fits: the usual cut
g1190=$(head -c 1190 /dev/zero | tr '\0' g)
printf '%s\n' "$(sed "2s/.*/$g1190/" "$d/ROADMAP.md")" > "$d/ROADMAP.md"
check "run: goal sentence alone near the byte cap: the usual truncation" "$d" "$(json_cwd "$d")" "$W
$H
$g1190
$T"

# AC38: no `Run:` line (or no `Items:` list), output byte for byte as today, even with a valid run index on disk
# check_bytes <name> <dir> <expected-bytes as a printf format>
check_bytes() {
  (cd "$2" && printf '%s' "$(json_cwd "$2")" | python3 "$goal" > "$work/bytes.out" 2>"$work/err") && rc=0 || rc=$?
  # shellcheck disable=SC2059 # the expected output is the format
  printf "$3" > "$work/bytes.want"
  if [ "$rc" = 0 ] && [ ! -s "$work/err" ] && cmp -s "$work/bytes.want" "$work/bytes.out"; then pass "$1"
  else fail "$1 (rc=$rc)"; od -c "$work/bytes.out" | head -20; fi
}
d=$(run_fixture norun1 "$RUNINDEX")
printf '## Current goal\nShop launch.\nPlan: docs/plans/p.md\n  Run: %s/\nItems:\n- Product search (spec docs/specs/2026-12-18-search.md, plan x)\n\n## Later\n' "$RUNDIR" > "$d/ROADMAP.md"
check_bytes "no Run: line (only an indented one): output byte for byte as today" "$d" "$W\n$H\nShop launch.\nPlan: docs/plans/p.md\n  Run: $RUNDIR/\nItems:\n- Product search (spec docs/specs/2026-12-18-search.md, plan x)\n"
d=$(run_fixture norun2 "$RUNINDEX")
printf '## Current goal\nShop launch.\nRun: %s/\nItem list:\n- Product search (spec docs/specs/2026-12-18-search.md, plan x)\n' "$RUNDIR" > "$d/ROADMAP.md"
check_bytes "Run: line without an Items: line: output byte for byte as today" "$d" "$W\n$H\nShop launch.\nRun: $RUNDIR/\nItem list:\n- Product search (spec docs/specs/2026-12-18-search.md, plan x)\n"
d=$(fixture norun3)
printf "$GOALMD" > "$d/ROADMAP.md"
check_bytes "plain goal: output byte for byte as today" "$d" "$W\n$H\nShip 0.8.0.\nSecond line.\n"

d=$(fixture runnofolder)
printf '%s\n' "$RUNMD" > "$d/ROADMAP.md"
check "run: Run: names a missing folder: static list" "$d" "$(json_cwd "$d")" "$W
$RUNSTATIC"

d=$(fixture none)
check "no ROADMAP.md" "$d" "$(json_cwd "$d")" "$W"

d=$(fixture nosection)
printf '# Roadmap\n## Other\nstuff\n' > "$d/ROADMAP.md"
check "no section" "$d" "$(json_cwd "$d")" "$W"

d=$(fixture empty)
printf '## Current goal\n\n   \n## Other\nstuff\n' > "$d/ROADMAP.md"
check "empty section" "$d" "$(json_cwd "$d")" "$W"

d=$(fixture second)
printf '## First\nalpha\n## Current goal\nbeta\n' > "$d/ROADMAP.md"
check "heading not first H2" "$d" "$(json_cwd "$d")" "$W
$H
beta"

d=$(fixture ends)
printf '## Current goal\none\n### sub\ntwo\n## Next\nthree\n' > "$d/ROADMAP.md"
check "section ends at next ## (### stays)" "$d" "$(json_cwd "$d")" "$W
$H
one
### sub
two"

d=$(fixture crlf)
printf '## Current goal  \r\nalpha\r\nbeta\r\n## Next\r\nx\r\n' > "$d/ROADMAP.md"
check "CRLF file, trailing spaces on heading" "$d" "$(json_cwd "$d")" "$W
$H
alpha
beta"

d=$(fixture badutf)
printf '## Current goal\nbad \xff\xfe byte\n' > "$d/ROADMAP.md"
check "non-UTF-8 file" "$d" "$(json_cwd "$d")" "$W"

d=$(fixture isdir)
mkdir "$d/ROADMAP.md"
check "ROADMAP.md is a directory" "$d" "$(json_cwd "$d")" "$W"

d=$(fixture lines)
{ echo '## Current goal'; for i in $(seq 1 20); do echo "line $i"; done; } > "$d/ROADMAP.md"
check "truncated at 15 lines" "$d" "$(json_cwd "$d")" "$W
$H
line 1
line 2
line 3
line 4
line 5
line 6
line 7
line 8
line 9
line 10
line 11
line 12
line 13
line 14
line 15
$T"

d=$(fixture exact15)
{ echo '## Current goal'; for i in $(seq 1 15); do echo "line $i"; done; } > "$d/ROADMAP.md"
check "exactly 15 lines not truncated" "$d" "$(json_cwd "$d")" "$W
$H
line 1
line 2
line 3
line 4
line 5
line 6
line 7
line 8
line 9
line 10
line 11
line 12
line 13
line 14
line 15"

d=$(fixture planline)
printf '## Current goal\nShip plans in the repo.\nPlan: docs/plans/2026-11-15-plans-in-repo.md\nParent: x\n\n## Next\nz\n' > "$d/ROADMAP.md"
check "Plan: line right after the goal sentence is printed" "$d" "$(json_cwd "$d")" "$W
$H
Ship plans in the repo.
Plan: docs/plans/2026-11-15-plans-in-repo.md
Parent: x"

d=$(fixture bytes)
a300=$(head -c 300 /dev/zero | tr '\0' a)
{ echo '## Current goal'; for i in 1 2 3 4 5; do echo "$a300"; done; } > "$d/ROADMAP.md"
check "truncated by 1200 bytes (3 whole 301-byte lines fit)" "$d" "$(json_cwd "$d")" "$W
$H
$a300
$a300
$a300
$T"

d=$(fixture malformed)
printf '## Current goal\nfallback\n' > "$d/ROADMAP.md"
run_hook "$d" 'not json {'
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$W
$H
fallback" ] && pass "malformed stdin falls back to cwd" || { fail "malformed stdin (rc=$rc err=[$err] out=[$out])"; }
run_hook "$d" ''
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$W
$H
fallback" ] && pass "empty stdin falls back to cwd" || { fail "empty stdin (rc=$rc err=[$err] out=[$out])"; }
run_hook "$d" '{"cwd": 5}'
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$W
$H
fallback" ] && pass "non-string cwd falls back to cwd" || { fail "non-string cwd (rc=$rc err=[$err] out=[$out])"; }

d=$(fixture elsewhere)
mkdir -p "$d/proj" "$d/other"
printf '## Current goal\nfrom proj\n' > "$d/proj/ROADMAP.md"
printf '## Current goal\nfrom other\n' > "$d/other/ROADMAP.md"
run_hook "$d/other" "$(json_cwd "$d/proj")"
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$W
$H
from proj" ] && pass "stdin cwd wins over process cwd" || { fail "stdin cwd (rc=$rc err=[$err] out=[$out])"; }

d=$(fixture big)
{ echo '## Current goal'; echo 'big file goal'; head -c 5000000 /dev/zero | tr '\0' x; echo; } > "$d/ROADMAP.md"
check "5 MB ROADMAP.md: workflow line, goal header, first line, truncation marker" "$d" "$(json_cwd "$d")" "$W
$H
big file goal
$T"

d=$(fixture bigns)
head -c 5000000 /dev/zero | tr '\0' x > "$d/ROADMAP.md"
check "5 MB ROADMAP.md without a goal section: only the workflow line" "$d" "$(json_cwd "$d")" "$W"

# AC2/AC4: with no goal, stdout is exactly one line (newline-terminated), exit 0, empty stderr; AC6: byte bound on the line
d=$(fixture noroadmap)
run_hook "$d" "$(json_cwd "$d")"
lines=$(printf '%s\n' "$out" | wc -l | tr -d ' ')
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$lines" = 1 ] && pass "no goal: exactly one line, exit 0, empty stderr" || fail "no goal one line (rc=$rc lines=$lines err=[$err])"
bytes=$(printf '%s' "$out" | wc -c | tr -d ' ')
[ "$bytes" -le 150 ] && pass "workflow line is at most 150 bytes ($bytes)" || fail "workflow line too long ($bytes bytes)"
for stdin in 'not json {' '' '{"cwd": 5}'; do
  run_hook "$d" "$stdin"
  [ "$rc" = 0 ] && [ -z "$err" ] && [ "$out" = "$W" ] && pass "no goal, stdin [$stdin]: only the workflow line" || fail "no goal, stdin [$stdin] (rc=$rc err=[$err] out=[$out])"
done
d=$(fixture missingdir)
check "cwd that does not exist: only the workflow line" "$d" "$(json_cwd "$d/nope")" "$W"

# hooks.json: PreToolUse entries equal a pinned value; the usage hook's other entries present
U='{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/usage_log.py\"","timeout":5}'
AU='{"type":"command","command":"[ -z \"$ORDO_PROJECTRUN\" ] || python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/audit_hook.py\"","timeout":10}'
want='[{"hooks":[{"command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/guard_bash.py\"","timeout":10,"type":"command"},{"command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" gate","timeout":5,"type":"command"}],"matcher":"Bash|Edit|Write|NotebookEdit"},{"hooks":['"$(printf '%s' "$U" | jq -S -c .)"'],"matcher":"Skill|Agent|Bash|Monitor"},{"hooks":[{"command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" review","timeout":5,"type":"command"}],"matcher":"Agent"},{"hooks":['"$(printf '%s' "$AU" | jq -S -c .)"'],"matcher":"*"}]'
got=$(jq -S -c '.hooks.PreToolUse' "$root/plugins/ordo/hooks/hooks.json")
[ "$want" = "$got" ] && pass "PreToolUse entries equal the pinned value" || fail "PreToolUse entries differ from the pinned value: $got"
ss=$(jq -c '.hooks.SessionStart' "$root/plugins/ordo/hooks/hooks.json")
[ "$ss" = '[{"matcher":"startup|resume|compact","hooks":[{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/goal_context.py\"","timeout":5},{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/settings_check.py\"","timeout":5}]},{"matcher":"startup|clear","hooks":['"$U"']},{"hooks":[{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" reset","timeout":5}]}]' ] \
  && pass "SessionStart entries" || fail "SessionStart entries: $ss"
se=$(jq -c '.hooks.SessionEnd' "$root/plugins/ordo/hooks/hooks.json")
[ "$se" = '[{"hooks":['"$U"']},{"hooks":[{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" reset","timeout":5}]}]' ] && pass "SessionEnd entries" || fail "SessionEnd entry: $se"
pa=$(jq -c '.hooks.PostToolUse' "$root/plugins/ordo/hooks/hooks.json")
[ "$pa" = '[{"matcher":"Agent|Skill|Bash|Monitor","hooks":['"$U"']},{"matcher":"Skill","hooks":[{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" record","timeout":5}]},{"matcher":"*","hooks":['"$AU"']}]' ] && pass "PostToolUse entries" || fail "PostToolUse entry: $pa"
pf=$(jq -c '.hooks.PostToolUseFailure' "$root/plugins/ordo/hooks/hooks.json")
[ "$pf" = '[{"matcher":"Agent|Skill|Bash|Monitor","hooks":['"$U"']},{"matcher":"*","hooks":['"$AU"']}]' ] && pass "PostToolUseFailure entries" || fail "PostToolUseFailure entries: $pf"
for ev in PermissionRequest PermissionDenied; do
  pr=$(jq -c ".hooks.$ev" "$root/plugins/ordo/hooks/hooks.json")
  [ "$pr" = '[{"matcher":"Skill|Agent|Bash|Monitor","hooks":['"$U"']}]' ] && pass "$ev entry" || fail "$ev entry: $pr"
done
for ev in SubagentStart SubagentStop; do
  pr=$(jq -c ".hooks.$ev" "$root/plugins/ordo/hooks/hooks.json")
  [ "$pr" = '[{"hooks":['"$U"']},{"hooks":['"$AU"']}]' ] && pass "$ev entries" || fail "$ev entries: $pr"
done

echo
finished=1
if [ "$fails" -eq 0 ]; then echo "all passed"; else echo "$fails failed"; exit 1; fi
