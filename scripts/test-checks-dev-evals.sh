#!/bin/bash
# Free tests for the dev, reviewer and architect eval cases of the design-checks work (part 20b, T1b): no agent runs,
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

echo "test-checks-dev-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
