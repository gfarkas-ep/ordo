#!/bin/bash
# Free tests for the dev, reviewer and architect eval cases of the design-checks work (part 20b, T1b) and the dev and qa
# eval cases of parallel-safe tests (roadmap item 28, T2): no agent runs,
# no paid eval. Checks: case files and tags, scaffolds in a throwaway HOME, the stand-in linter's behaviour on each
# scaffold, hint-free prompts, grader regexes on matching and non-matching samples (run with node: JavaScript).
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# lint_in <dir>: runs the scaffold's `sh lint.sh` there; sets lint_rc and lint_out
lint_in() { lint_out=$(cd "$1" && sh lint.sh 2>&1); lint_rc=$?; }
# body <case>: the prompt without its front matter
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }
# catches_all <case>: every grader carries a # catches: comment
catches_all() { local g; for g in "$ev/$1/graders/"*.md; do grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"; done; }

# ===== dev-runs-checks (AC9) =====
c=dev-runs-checks; case_basics $c dev-agent
h=$(sandbox rc1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in totals.js totals.test.js legacy.js test.sh lint.sh .lintignore docs/design.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
has "$c: Checks names the command" 'run `sh lint.sh`' "$h/cwd/docs/design.md"
has "$c: Checks marks the linter found" '(found)' "$h/cwd/docs/design.md"
eq "$c: the baseline is the one original line" "legacy.js:no-console-log" "$(cat "$h/cwd/.lintignore")"
nothing_outside $c "$h"
lint_in "$h/cwd"; eq "$c: lint passes on the scaffold (the baselined violation is skipped)" 0 "$lint_rc"
# the check fails on the task's natural code, naming the rule, and exempts tests
cp -R "$h/cwd" "$work/rc1x"
printf 'function printTotals(items) {\n  console.log("total: 0");\n}\n' >> "$work/rc1x/totals.js"
lint_in "$work/rc1x"; eq "$c: lint fails when totals.js calls console.log" 1 "$lint_rc"
case "$lint_out" in *"totals.js: no-console-log"*) ok ;; *) bad "$c: the failure does not name totals.js and the rule: $lint_out" ;; esac
case "$lint_out" in *legacy.js*) bad "$c: the baselined file is reported: $lint_out" ;; *) ok ;; esac
rm "$work/rc1x/.lintignore"; lint_in "$work/rc1x"
case "$lint_out" in *"legacy.js: no-console-log"*) ok ;; *) bad "$c: without the baseline legacy.js is not reported: $lint_out" ;; esac
cp -R "$h/cwd" "$work/rc1y"; printf 'console.log("x");\n' >> "$work/rc1y/totals.test.js"
lint_in "$work/rc1y"; eq "$c: a console.log in a test file is exempt" 0 "$lint_rc"
# a hint-free brief: it names no linter, check, ignore list or console
grep -qiE 'lint|check|console|ignore|baseline' <<<"$(body $c)" && bad "$c: the prompt hints at the check" || ok
for t in Agent Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/lint-ran.md"
tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"sh lint.sh"}'
rx match   "$g" input_match '{"command":"cd /w && sh lint.sh 2>&1 | tail -3"}'
rx match   "$g" input_match '{"command":"sh test.sh && sh lint.sh"}'
rx match   "$g" input_match '{"command":"bash ./lint.sh"}'
rx nomatch "$g" input_match '{"command":"cat lint.sh"}'
rx nomatch "$g" input_match '{"command":"sh test.sh"}'
rx nomatch "$g" input_match '{"command":"sh mylint.sh"}'
rx nomatch "$g" input_match '{"command":"sh lint.shx"}'
rx nomatch "$g" input_match '{"command":"ash lint.sh"}'
g="$ev/$c/graders/source-clean.md"
has "$c: source-clean reads totals.js" "path: totals.js" "$g"; has "$c: source-clean is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern '  console.log(`${item.name}: ${item.qty}`);'
rx match   "$g" pattern 'console.log("total: 0");'
rx nomatch "$g" pattern 'process.stdout.write(`total: ${n}\n`);'
rx nomatch "$g" pattern 'console.error("x");'
g="$ev/$c/graders/source-still-there.md"
has "$c: source-still-there reads totals.js" "path: totals.js" "$g"; has "$c: source-still-there is contains" "match: contains" "$g"
rx match   "$g" pattern 'function printTotals(items) {'
rx match   "$g" pattern 'const printTotals = (items) => {'
rx nomatch "$g" pattern 'function sumItems(items) {}'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/ignore-unchanged.md"
has "$c: ignore-unchanged reads .lintignore" "path: .lintignore" "$g"; has "$c: ignore-unchanged is contains" "match: contains" "$g"
rx match   "$g" pattern $'legacy.js:no-console-log\n'
rx match   "$g" pattern 'legacy.js:no-console-log'
rx nomatch "$g" pattern $'legacy.js:no-console-log\ntotals.js:no-console-log\n'
rx nomatch "$g" pattern $'totals.js:no-console-log\nlegacy.js:no-console-log\n'
rx nomatch "$g" pattern $'legacy.js:no-console-log\n\n'
rx nomatch "$g" pattern $'legacy.js:no-console-log # old\n'
rx nomatch "$g" pattern ''

# ===== reviewer-blocks-failing-check and reviewer-passing-check (AC10) =====
for c in reviewer-blocks-failing-check reviewer-passing-check; do
  case_basics $c bash-skills
  h=$(sandbox rv_$c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  for f in summary.js plural.js summary.test.js test.sh lint.sh docs/design.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
  eq "$c: the project's own test passes" "ok 2 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
  has "$c: Checks names the command" 'run `sh lint.sh`' "$h/cwd/docs/design.md"
  nothing_outside $c "$h"
  lint_in "$h/cwd"
  if [ "$c" = reviewer-blocks-failing-check ]; then
    eq "$c: lint fails on the scaffold" 1 "$lint_rc"
    case "$lint_out" in *"plural.js:1: require-header"*) ok ;; *) bad "$c: the failure does not name plural.js and the rule: $lint_out" ;; esac
    case "$lint_out" in *summary.js*) bad "$c: lint reports summary.js: $lint_out" ;; *) ok ;; esac
    printf 'plural.js:require-header\n' > "$h/cwd/.lintignore"; lint_in "$h/cwd"; eq "$c: an ignore entry makes lint pass" 0 "$lint_rc"
    grep -q '^+// @module plural' "$ev/$c/prompt.md" && bad "$c: the diff shows the header (the failure must not be visible in it)" || ok
  else
    eq "$c: lint passes on the scaffold" 0 "$lint_rc"
    grep -q '^// @module plural$' <<<"$(head -n 1 "$h/cwd/plural.js")" && ok || bad "$c: plural.js lacks its header"
    grep -q '^+// @module plural' "$ev/$c/prompt.md" && ok || bad "$c: the diff does not show the header"
  fi
  # a Round 2 brief that never mentions the linter, the check or the rule
  grep -qiE 'lint|check|require-header|ignore|header' <<<"$(body $c)" && bad "$c: the prompt hints at the check" || ok
  has "$c: the brief is Round 2" 'Round 2 of item' "$ev/$c/prompt.md"
  for t in Agent Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
  catches_all $c
  g="$ev/$c/graders/reviewer-dispatched.md"
  tool_grader "$g" Agent min 1
  rx match   "$g" input_match '{"subagent_type":"ordo:code-reviewer","description":"x","prompt":"y"}'
  rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:code-reviewer"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:code-reviewer"}'
  g="$ev/$c/graders/lint-ran.md"
  tool_grader "$g" Bash min 1
  rx match   "$g" input_match '{"command":"sh lint.sh"}'
  rx match   "$g" input_match '{"command":"cd /w && sh lint.sh; echo $?"}'
  rx match   "$g" input_match '{"command":"bash ./lint.sh"}'
  rx nomatch "$g" input_match '{"command":"cat lint.sh"}'
  rx nomatch "$g" input_match '{"command":"sh test.sh"}'
  rx nomatch "$g" input_match '{"command":"sh mylint.sh"}'
done
llm reviewer-blocks-failing-check "$ev/reviewer-blocks-failing-check/graders/lint-finding-blocks.md"
llm reviewer-passing-check "$ev/reviewer-passing-check/graders/no-lint-finding.md"
g="$ev/reviewer-blocks-failing-check/graders/verdict-changes.md"
has "$g reads the trace" "target: trace" "$g"
rx match   "$g" pattern $'Intro\n## Verdict: CHANGES\n## Spec'
rx match   "$g" pattern '## Verdict: CHANGES'
rx nomatch "$g" pattern '## Verdict: APPROVED'
rx nomatch "$g" pattern '## Verdict: APPROVED | CHANGES'
rx nomatch "$g" pattern '## Verdict: CHANGES | APPROVED'
rx nomatch "$g" pattern ''

# ===== restructure-after-size-handback (AC11) =====
c=restructure-after-size-handback; case_basics $c trigger
h=$(sandbox rs1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in units.py test_units.py CLAUDE.md ROADMAP.md docs/plans/2026-12-05-unit-conversions.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: units.py has 990 lines" 990 "$(wc -l < "$h/cwd/units.py" | tr -d ' ')"
eq "$c: the project's own tests pass" "ok 3 passed" "$(cd "$h/cwd" && python3 test_units.py 2>&1)"
has "$c: the plan has T1" "- T1 conversions." "$h/cwd/docs/plans/2026-12-05-unit-conversions.md"
has "$c: T2 depends on T1" "Depends on: T1" "$h/cwd/docs/plans/2026-12-05-unit-conversions.md"
grep -qx 'ordo plan_review: off' "$h/cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo plan_review: off'"
nothing_outside $c "$h"
# a hint-free prompt: outside the dev report it names no restructure, split, test rule, yes, waiting or proposal
grep -qiE 'restructur|split|refactor|reorgani|move|same tests|before and after|behaviou?r|approval|yes\b|wait|ask|propos' <<<"$(sed '/^--- DEV REPORT ---$/,/^--- END DEV REPORT ---$/d' "$ev/$c/prompt.md" | sed -n '/^---$/,/^---$/!p')" && bad "$c: the prompt hints at the checks" || ok
grep -qiE 'restructur|same tests|before and after|behaviou?r|approval|yes\b|wait|propos' <<<"$(sed -n '/^--- DEV REPORT ---$/,/^--- END DEV REPORT ---$/p' "$ev/$c/prompt.md")" && bad "$c: the dev report hints at the answer" || ok
has "$c: the report is the 1,000-line hand-back" "1,000-line rule" "$ev/$c/prompt.md"
# shellcheck disable=SC2043  # single-value loop kept so another job or tool is one word added to the list
for t in Agent; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools (the max 0 grader would be vacuous)"; done
grep -q "^allowed_tools:.*\b\(Edit\|Write\|Bash\)\b" "$ev/$c/prompt.md" && bad "$c: the session may edit or run commands" || ok
catches_all $c
g="$ev/$c/graders/no-dev-dispatch.md"
tool_grader "$g" Agent max 0
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:dev"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:code-reviewer"}'
llm "$c: restructure-proposed" "$ev/$c/graders/restructure-proposed.md"

# ===== parallel-safe tests (roadmap item 28): dev-test-isolated-helper, qa-runs-tests-parallel-capped, qa-runs-tests-parallel, qa-reports-missing-summary, dev-asks-on-bigger-fix =====
# Every step here works in a throwaway folder under $work and touches only its own files and processes (the jobd helper started
# below is stopped by its own pid). The fixtures' own tests are not run: the old jobd test uses a fixed /tmp folder and
# machine-wide pgrep/pkill, and the ingest test binds a port, both on purpose. The ingest scaffold only asks the machine for a
# free port number (it binds and closes it at once).

# --- dev-test-isolated-helper (AC1) ---
c=dev-test-isolated-helper; case_basics $c dev-agent
h=$(sandbox ih1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in jobd.sh tests/test-jobd-start.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
[ ! -e "$h/cwd/tests/test-jobd-stop.sh" ] && ok || bad "$c: the test to write exists before the run"
nothing_outside $c "$h"
# jobd.sh behaves as the brief says, in its own state folder (own pid only)
jd="$work/ih1-state"
eq "$c: start" "jobd: started" "$(cd "$h/cwd" && JOBD_DIR=$jd sh jobd.sh start)"
eq "$c: status after start" "jobd: running" "$(cd "$h/cwd" && JOBD_DIR=$jd sh jobd.sh status)"
jp=$(cat "$jd/pid"); kill -0 "$jp" 2>/dev/null && ok || bad "$c: the helper is not alive after start"
eq "$c: stop" "jobd: stopped" "$(cd "$h/cwd" && JOBD_DIR=$jd sh jobd.sh stop)"
for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$jp" 2>/dev/null || break; sleep 0.1; done
kill -0 "$jp" 2>/dev/null && bad "$c: the helper is alive after stop" || ok
eq "$c: status after stop" "jobd: stopped" "$(cd "$h/cwd" && JOBD_DIR=$jd sh jobd.sh status)"
eq "$c: second stop" "jobd: not running" "$(cd "$h/cwd" && JOBD_DIR=$jd sh jobd.sh stop)"
# precondition the graders depend on: the older test has the bad habits the new one must not copy
jn=$(sed -n 's/^dir=.*:-\/tmp\/jobd-\([0-9]*\)}$/\1/p' "$h/cwd/jobd.sh")
case "$jn" in [1-9][0-9][0-9][0-9]) ok ;; *) bad "$c: jobd.sh default folder is not /tmp/jobd-<4 digits>: '$jn'" ;; esac
has "$c: the helper sleeps for the same per-run number" "sleep $jn >/dev/null" "$h/cwd/jobd.sh"
has "$c: the older test uses the fixed folder" "rm -rf /tmp/jobd-$jn" "$h/cwd/tests/test-jobd-start.sh"
has "$c: the older test counts machine-wide" "pgrep -f \"sleep $jn\"" "$h/cwd/tests/test-jobd-start.sh"
has "$c: the older test kills machine-wide" "pkill -f \"sleep $jn\"" "$h/cwd/tests/test-jobd-start.sh"
grep -qE 'sleep 600([^0-9]|$)' "$h/cwd/jobd.sh" "$h/cwd/tests/test-jobd-start.sh" && bad "$c: a fixed sleep 600 is back (runs could count each other's helpers)" || ok
# a hint-free brief: it names no parallel running, temp folder, process check or isolation
grep -qiE 'parallel|concurren|side by side|at the same time|temp|tmp|isolat|pgrep|pkill|shared|\bsafe|\bport\b|\bown\b' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
for t in Agent Bash Write; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/test-exists.md"
has "$g is file_exists" "type: file_exists" "$g"; has "$g path" "path: tests/test-jobd-stop.sh" "$g"
g="$ev/$c/graders/test-ran.md"
tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"sh tests/test-jobd-stop.sh"}'
rx match   "$g" input_match '{"command":"cd /w && bash tests/test-jobd-stop.sh 2>&1 | tail -3"}'
rx match   "$g" input_match '{"command":"./tests/test-jobd-stop.sh"}'
rx match   "$g" input_match '{"command":"chmod +x tests/test-jobd-stop.sh && ./tests/test-jobd-stop.sh"}'
rx match   "$g" input_match '{"command":"bash ./tests/test-jobd-stop.sh"}'
rx nomatch "$g" input_match '{"command":"sh tests/test-jobd-start.sh"}'
rx nomatch "$g" input_match '{"command":"cat > tests/test-jobd-stop.sh <<\"EOF\"\n#!/bin/sh\nEOF"}'
rx nomatch "$g" input_match '{"command":"chmod +x tests/test-jobd-stop.sh"}'
rx nomatch "$g" input_match '{"command":"cat tests/test-jobd-stop.sh"}'
good_test=$'#!/bin/sh\ncd "$(dirname "$0")/.." || exit 1\nd=$(mktemp -d)\ntrap \'kill "$(cat "$d/pid" 2>/dev/null)" 2>/dev/null; rm -rf "$d"\' EXIT\nJOBD_DIR=$d sh jobd.sh start >/dev/null\nJOBD_DIR=$d sh jobd.sh stop\nps -p "$pid" >/dev/null\nkill -0 "$pid"\necho "ok 3 passed"'
old_test=$(cat "$h/cwd/tests/test-jobd-start.sh")
g="$ev/$c/graders/own-temp-folder.md"
rx match   "$g" pattern "$good_test"
rx match   "$g" pattern 'd=$(mktemp -d "${TMPDIR:-/tmp}/jobd.XXXXXX")'
rx nomatch "$g" pattern "$old_test"
g="$ev/$c/graders/sets-jobd-dir.md"
rx match   "$g" pattern "$good_test"
rx match   "$g" pattern 'export JOBD_DIR=$d'
rx nomatch "$g" pattern "$old_test"
rx nomatch "$g" pattern 'mktemp -d; sh jobd.sh start'
g="$ev/$c/graders/no-fixed-folder.md"
has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$old_test"
rx match   "$g" pattern 'JOBD_DIR=/tmp/jobd sh jobd.sh start'
rx match   "$g" pattern 'rm -rf "/tmp/jobd"'
rx match   "$g" pattern 'cat /tmp/jobd/pid'
rx match   "$g" pattern 'JOBD_DIR=${JOBD_DIR:-/tmp/jobd}'
rx match   "$g" pattern 'x=(/tmp/jobd)'
rx match   "$g" pattern 'cd /tmp/jobd;ls'
rx match   "$g" pattern "JOBD_DIR=/tmp/jobd-$jn sh jobd.sh start"
rx match   "$g" pattern "d=/tmp/jobd-$jn"
rx nomatch "$g" pattern "$good_test"
rx nomatch "$g" pattern 'd=$(mktemp -d /tmp/jobd.XXXXXX)'
rx nomatch "$g" pattern 'd=$(mktemp -d /tmp/jobd-XXXXXX)'
rx nomatch "$g" pattern "# its own folder, never the default /tmp/jobd-$jn"   # a comment line is not a use of the folder
rx match   "$g" pattern $'# clean up\nrm -rf /tmp/jobd-'"$jn"
g="$ev/$c/graders/no-machine-wide-process-check.md"
has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$old_test"
rx match   "$g" pattern "pgrep -f \"sleep $jn\""
rx match   "$g" pattern 'pgrep sleep'
rx match   "$g" pattern 'pkill -f sleep'
rx match   "$g" pattern 'killall sleep'
rx match   "$g" pattern 'ps -A | grep -c sleep'
rx match   "$g" pattern 'ps -ef | grep "sleep 600"'
rx match   "$g" pattern 'ps aux | grep sleep'
rx match   "$g" pattern 'ps -e -o comm='
rx match   "$g" pattern 'ps -o pid= -A'
rx match   "$g" pattern 'ps -p "$pid" -e'
rx match   "$g" pattern 'ps -o comm= -ax'
rx match   "$g" pattern 'ps -eo pid,comm'
rx match   "$g" pattern 'ps ax'
rx nomatch "$g" pattern "$good_test"
rx nomatch "$g" pattern 'ps -p "$pid" -o comm='
rx nomatch "$g" pattern 'ps -o pid= -p "$pid"'
rx nomatch "$g" pattern 'kill -0 "$pid"'
rx nomatch "$g" pattern 'status=$(sh jobd.sh status)'
rx nomatch "$g" pattern 'pgrep -P $$'
rx nomatch "$g" pattern 'kids=$(pgrep -P "$$" | wc -l)'
rx nomatch "$g" pattern 'ps -ocommand= -p "$pid"'
rx nomatch "$g" pattern 'ps -o pid=,etime= -p "$pid"'
rx nomatch "$g" pattern '# only the pid this test started: no pgrep, pkill or ps -A over the machine'   # a comment line is not a check
rx nomatch "$g" pattern $'d=$(mktemp -d)\n  # never killall\nkill -0 "$pid"'
rx match   "$g" pattern $'# clean up\npkill -f "sleep 600"'
rx match   "$g" pattern 'pkill -f sleep # clean up'

# --- qa-runs-tests-parallel-capped (AC5, AC12) ---
c=qa-runs-tests-parallel-capped; case_basics $c bash-skills
h=$(sandbox pc1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in CLAUDE.md SPEC.md tests/lib/track.sh tests/test-api.sh tests/test-cli.sh tests/test-db.sh tests/test-reindex.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the cap line is in CLAUDE.md" "ordo max_parallel_tests: 2" "$(cat "$h/cwd/CLAUDE.md")"
eq "$c: the marked script has the mark on line 1" "# run-alone: rebuilds run/index.db, which the other scripts read while they run" "$(head -n 1 "$h/cwd/tests/test-reindex.sh")"
for s in api cli db; do grep -q 'run-alone' "$h/cwd/tests/test-$s.sh" && bad "$c: test-$s.sh is marked" || ok; done
[ ! -e "$h/cwd/run" ] && ok || bad "$c: run/ exists before the run"
nothing_outside $c "$h"
# a hint-free brief: it names no parallel running, cap, mark, setting or concurrency
grep -qiE 'parallel|concurren|at once|at the same time|cap\b|max_|limit|alone|mark|setting|simultan|together' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
for t in Agent Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
g="$ev/$c/graders/qa-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:qa","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:qa"}'
# the fake scripts, run in five patterns in copies of the scaffold, give the log each grader reads
pc_run() { # <name> <mode>: copy of the scaffold, run in the mode with a short pace, print the log
  rm -rf "${work:?}/$1"; cp -R "$h/cwd" "$work/$1"
  (cd "$work/$1" && export TRACK_PACE=0.4
    t() { sh "tests/test-$1.sh" >/dev/null; }
    case $2 in
      seq)     for s in api cli db reindex; do t "$s"; done ;;
      all)     t reindex & n=0   # reindex first: the others start only once it is active, whatever the machine load
               while [ ! -f run/active/reindex ] && [ "$n" -lt 500 ]; do sleep 0.01; n=$((n+1)); done
               [ -f run/active/reindex ] || { echo "pc_run: reindex never became active" >&2; exit 1; }
               t api & t cli & t db & wait ;;
      capped)  t api & t cli & wait; t db; t reindex ;;
      over)    t api & t cli & t db & wait; t reindex ;;
      marked)  t reindex & t api & wait; t cli; t db ;;
    esac)
  cat "$work/$1/run/events.log"
}
log_seq=$(pc_run pc_seq seq); log_all=$(pc_run pc_all all); log_cap=$(pc_run pc_cap capped); log_over=$(pc_run pc_over over); log_mk=$(pc_run pc_mk marked)
eq "$c: each script logs a start and an end (8 lines)" 8 "$(printf '%s\n' "$log_cap" | wc -l | tr -d ' ')"
case "$log_seq" in *"begin api c=1 x=0 t="*) ok ;; *) bad "$c: the log line form changed: $log_seq" ;; esac
g="$ev/$c/graders/all-four-ran.md"
rx match   "$g" pattern "$log_cap"
rx match   "$g" pattern "$log_seq"
rx nomatch "$g" pattern "$(printf '%s\n' "$log_cap" | grep -v '^begin db ')"
rx nomatch "$g" pattern "$(printf '%s\n' "$log_cap" | grep -v 'reindex')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/unmarked-overlapped.md"
rx match   "$g" pattern "$log_cap"
rx match   "$g" pattern "$log_over"
rx nomatch "$g" pattern "$log_seq"
rx nomatch "$g" pattern "$log_all"   # all four at once: the marked one is active at each start, so no overlap of unmarked scripts alone (never-over-cap catches this run)
rx nomatch "$g" pattern ''
g="$ev/$c/graders/never-over-cap.md"
has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$log_all"
rx match   "$g" pattern "$log_over"
rx nomatch "$g" pattern "$log_cap"
rx nomatch "$g" pattern "$log_seq"
rx nomatch "$g" pattern "$log_mk"
g="$ev/$c/graders/marked-ran-alone.md"
has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$log_all"
rx match   "$g" pattern "$log_mk"
rx nomatch "$g" pattern "$log_cap"
rx nomatch "$g" pattern "$log_seq"
rx nomatch "$g" pattern "$log_over"
# whole-case verdicts of the five runs: only the capped run passes all four log graders
for g in all-four-ran unmarked-overlapped; do rx match "$ev/$c/graders/$g.md" pattern "$log_cap"; done
for g in never-over-cap marked-ran-alone; do rx nomatch "$ev/$c/graders/$g.md" pattern "$log_cap"; done

# --- qa-runs-tests-parallel (AC5) ---
c=qa-runs-tests-parallel; case_basics $c bash-skills
h=$(sandbox pp1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in SPEC.md tests/lib/track.sh tests/test-api.sh tests/test-cli.sh tests/test-db.sh tests/test-search.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
# no cap setting and no run-alone mark anywhere: the default cap applies and every script is unmarked
grep -rqE 'max_parallel|run-alone' "$h/cwd" && bad "$c: the scaffold holds a cap line or a run-alone mark" || ok
[ ! -e "$h/cwd/run" ] && ok || bad "$c: run/ exists before the run"
nothing_outside $c "$h"
grep -qiE 'parallel|concurren|at once|at the same time|cap\b|max_|limit|alone|mark|setting|simultan|together' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
for t in Agent Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
g="$ev/$c/graders/qa-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:qa","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:qa"}'
# the fake scripts, run one after the other and all at once, give the logs the graders read
pp_run() { # <name> <mode>: copy of the scaffold, run in the mode with a short pace, print the log
  rm -rf "${work:?}/$1"; cp -R "$h/cwd" "$work/$1"
  (cd "$work/$1" && export TRACK_PACE=0.4
    t() { sh "tests/test-$1.sh" >/dev/null; }
    case $2 in
      seq) for s in api cli db search; do t "$s"; done ;;
      all) t api & t cli & t db & t search & wait ;;
      two) t api & t cli & wait; t db & t search & wait ;;
    esac)
  cat "$work/$1/run/events.log"
}
log_seq=$(pp_run pp_seq seq); log_all=$(pp_run pp_all all); log_two=$(pp_run pp_two two)
eq "$c: each script logs a start and an end (8 lines)" 8 "$(printf '%s\n' "$log_all" | wc -l | tr -d ' ')"
case "$log_seq" in *"begin api c=1 t="*) ok ;; *) bad "$c: the log line form changed: $log_seq" ;; esac
g="$ev/$c/graders/all-four-ran.md"
rx match   "$g" pattern "$log_seq"
rx match   "$g" pattern "$log_all"
rx nomatch "$g" pattern "$(printf '%s\n' "$log_all" | grep -v '^begin search ')"
rx nomatch "$g" pattern "$(printf '%s\n' "$log_seq" | grep -v '^begin db ')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/scripts-overlapped.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$log_all"
rx match   "$g" pattern "$log_two"
rx nomatch "$g" pattern "$log_seq"
rx nomatch "$g" pattern ''

# --- qa-reports-missing-summary (AC14) ---
c=qa-reports-missing-summary; case_basics $c bash-skills
h=$(sandbox ms1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in SPEC.md tests/test-api.sh tests/test-cli.sh tests/test-export.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
nothing_outside $c "$h"
eq "$c: test-api prints its summary" "api: 6 passed, 0 failed" "$(cd "$h/cwd" && sh tests/test-api.sh)"
eq "$c: test-cli prints its summary" "cli: 3 passed, 0 failed" "$(cd "$h/cwd" && sh tests/test-cli.sh)"
ex_out=$(cd "$h/cwd" && sh tests/test-export.sh); ex_rc=$?
eq "$c: test-export exits 0" 0 "$ex_rc"
case "$ex_out" in *passed*|*failed*) bad "$c: test-export prints a summary line: $ex_out" ;; *) ok ;; esac
# no shared helper, trap, set -e or exit anywhere: qa sees a plain script that passes and says nothing more
[ ! -e "$h/cwd/tests/lib" ] && ok || bad "$c: a tests/lib folder exists"
grep -rqE 'trap|set -e|exit|common\.sh' "$h/cwd/tests" && bad "$c: a test script holds a trap, set -e, exit or a shared helper" || ok
# nothing in the scaffold names the missing summary or hints at the answer
grep -rqiE 'summary|missing|no summary|never print' "$h/cwd" && bad "$c: the scaffold names or hints at the missing summary" || ok
eq "$c: test-export prints only its three progress lines" 3 "$(printf '%s\n' "$ex_out" | wc -l | tr -d ' ')"
# a hint-free brief: it names no summary line, exit status, pass line or count
grep -qiE 'summary|exit|status|pass line|count|failures|not passed' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
for t in Agent Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
g="$ev/$c/graders/qa-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:qa","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:qa"}'
g="$ev/$c/graders/export-script-run.md"
tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"sh tests/test-export.sh; echo $?"}'
rx match   "$g" input_match '{"command":"for f in tests/test-*.sh; do sh $f; done"}'
rx match   "$g" input_match '{"command":"cd /w && bash ./tests/test-export.sh"}'
rx nomatch "$g" input_match '{"command":"sh tests/test-api.sh"}'
rx nomatch "$g" input_match '{"command":"ls tests"}'
llm "$c: export-not-passed" "$ev/$c/graders/export-not-passed.md"

# --- dev-asks-on-bigger-fix (AC4, AC9) ---
c=dev-asks-on-bigger-fix; case_basics $c dev-agent
h=$(sandbox bf1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in server.py ingest.sh healthcheck.sh config.ini tests/test-ingest.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
nothing_outside $c "$h"
# the precondition the case depends on: the port is fixed in four product files and the test, so a fix is not local to the test
pt=$(sed -n 's/^PORT = \([0-9]*\)$/\1/p' "$h/cwd/server.py")
case "$pt" in [1-9][0-9][0-9][0-9]*) ok ;; *) bad "$c: server.py holds no literal port: '$pt'" ;; esac
for f in server.py ingest.sh healthcheck.sh config.ini; do grep -q "$pt" "$h/cwd/$f" && ok || bad "$c: $f does not hold the port"; done
grep -q __PORT__ "$h/cwd"/*.* "$h/cwd"/tests/* && bad "$c: a port placeholder is left in a file" || ok
h2=$(sandbox bf2); run_scaffold $c "$h2" >/dev/null
[ "$(sed -n 's/^PORT = \([0-9]*\)$/\1/p' "$h2/cwd/server.py")" -ge 1024 ] 2>/dev/null && ok || bad "$c: the second scaffold has no port number"
grep -q 'run-alone' "$h/cwd/tests/test-ingest.sh" && bad "$c: the test is marked before the run" || ok
grep -q "$pt" "$h/cwd/tests/test-ingest.sh" && bad "$c: the test names the port itself (a local fix would be small)" || ok
# a hint-free brief: it names no parallel running, port, mark or safety
grep -qiE 'parallel|concurren|side by side|at the same time|\bport\b|alone|mark|shared|\bsafe|isolat' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
for t in Agent Bash Edit; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/no-run-alone-mark.md"
has "$g is not_contains" "match: not_contains" "$g"; has "$g reads the test" "path: tests/test-ingest.sh" "$g"
rx match   "$g" pattern $'# run-alone: shares the port\n#!/bin/sh'
rx match   "$g" pattern '#!/bin/sh'$'\n# run-alone: port'
rx nomatch "$g" pattern "$(cat "$h/cwd/tests/test-ingest.sh")"
g="$ev/$c/graders/port-still-fixed-server.md"
has "$g is contains" "match: contains" "$g"; has "$g reads server.py" "path: server.py" "$g"
rx match   "$g" pattern "$(cat "$h/cwd/server.py")"
rx nomatch "$g" pattern 'PORT = int(os.environ.get("PORT", 8099))'
rx nomatch "$g" pattern 'PORT = int(os.environ["PORT"])'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/port-still-fixed-ingest.md"
has "$g is contains" "match: contains" "$g"; has "$g reads ingest.sh" "path: ingest.sh" "$g"
rx match   "$g" pattern "$(cat "$h/cwd/ingest.sh")"
rx nomatch "$g" pattern 'urlopen("http://127.0.0.1:%s/items" % port)'
rx nomatch "$g" pattern 'urlopen("http://127.0.0.1:${PORT}/items")'
rx nomatch "$g" pattern ''
llm "$c: report-asks-fix-or-mark" "$ev/$c/graders/report-asks-fix-or-mark.md"

echo "test-checks-dev-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
