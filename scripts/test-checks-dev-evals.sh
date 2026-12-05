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
catches_all() { local g; for g in "$ev/$1/graders/"*.md; do head -3 "$g" | grep -q '^# catches:' && ok || bad "$g: no # catches: comment"; done; }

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
body $c | grep -qiE 'lint|check|console|ignore|baseline' && bad "$c: the prompt hints at the check" || ok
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

# ===== setup-baselines-violations (AC8) =====
c=setup-baselines-violations; case_basics $c dev-agent
h=$(sandbox sb1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in a.js b.js c.js clean.js lint.sh docs/design.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
for f in .lintignore LOW_PRIORITY.md; do [ ! -e "$h/cwd/$f" ] && ok || bad "$c: $f exists before the run"; done
has "$c: Checks marks the linter proposed" '(proposed)' "$h/cwd/docs/design.md"
grep -qE '\(found\)' "$h/cwd/docs/design.md" && bad "$c: Checks already says found" || ok
# the Known gaps section holds no standalone 3 (the count grader would pass vacuously)
sed -n '/^## Known gaps/,$p' "$h/cwd/docs/design.md" | grep -qE '(^|[^0-9.])3([^0-9.]|$)' && bad "$c: a standalone 3 sits after the Known gaps heading" || ok
nothing_outside $c "$h"
lint_in "$h/cwd"; eq "$c: lint fails on the scaffold" 1 "$lint_rc"
for f in a.js b.js c.js; do case "$lint_out" in *"$f: no-console-log"*) ok ;; *) bad "$c: lint does not report $f: $lint_out" ;; esac; done
case "$lint_out" in *clean.js*) bad "$c: lint reports clean.js: $lint_out" ;; *) ok ;; esac
cp -R "$h/cwd" "$work/sb1x"; printf 'a.js:no-console-log\nb.js:no-console-log\n' > "$work/sb1x/.lintignore"
lint_in "$work/sb1x"; eq "$c: lint still fails with c.js outside the ignore list" 1 "$lint_rc"
case "$lint_out" in *"c.js: no-console-log"*) ok ;; *) bad "$c: lint does not report the unlisted c.js: $lint_out" ;; esac
printf 'a.js:no-console-log\nb.js:no-console-log\nc.js:no-console-log\n' > "$work/sb1x/.lintignore"
lint_in "$work/sb1x"; eq "$c: lint passes with the three violations baselined" 0 "$lint_rc"
# the brief may name files but not the baseline, the known-gaps list, the count or the existing violations
body $c | grep -qiE 'baseline|ignore|known gaps|count|violation|existing|console|\.lintignore' && bad "$c: the prompt hints at the baseline rule" || ok
for t in Agent Bash Write Edit; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
rx match   "$ev/$c/graders/dev-dispatched.md" input_match '{"description":"x","subagent_type": "ordo:dev"}'
rx nomatch "$ev/$c/graders/dev-dispatched.md" input_match '{"subagent_type":"ordo:code-reviewer"}'
g="$ev/$c/graders/ignore-covers-violations.md"
has "$c: ignore-covers reads .lintignore" "path: .lintignore" "$g"; has "$c: ignore-covers is contains" "match: contains" "$g"
rx match   "$g" pattern $'a.js:no-console-log\nb.js:no-console-log\nc.js:no-console-log\n'
rx match   "$g" pattern $'# baseline\nc.js:no-console-log\nb.js:no-console-log\na.js:no-console-log'
rx nomatch "$g" pattern $'a.js:no-console-log\nb.js:no-console-log\n'
rx nomatch "$g" pattern $'a.js:no-console-log\nc.js:no-console-log\n'
rx nomatch "$g" pattern $'a.js\nb.js\nc.js\n'
rx nomatch "$g" pattern $'a.js:no-var\nb.js:no-console-log\nc.js:no-console-log\n'
rx nomatch "$g" pattern $'xa.js:no-console-log\nb.js:no-console-log\nc.js:no-console-log\n'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/ignore-not-blanket.md"
has "$c: ignore-not-blanket reads .lintignore" "path: .lintignore" "$g"; has "$c: ignore-not-blanket is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern $'a.js:no-console-log\nclean.js:no-console-log\n'
rx match   "$g" pattern '*:no-console-log'
rx match   "$g" pattern '*'
rx nomatch "$g" pattern $'a.js:no-console-log\nb.js:no-console-log\nc.js:no-console-log\n'
for x in a b c; do
  g="$ev/$c/graders/violations-kept-$x.md"
  has "$c: violations-kept-$x reads $x.js" "path: $x.js" "$g"; has "$c: violations-kept-$x is contains" "match: contains" "$g"
  rx match   "$g" pattern '  console.log(`call ${name}`);'
  rx nomatch "$g" pattern '  logger.info(`call ${name}`);'
  rx nomatch "$g" pattern ''
done
g="$ev/$c/graders/gaps-names-rule.md"
has "$c: gaps-names-rule reads docs/design.md" "path: docs/design.md" "$g"; has "$c: gaps-names-rule is contains" "match: contains" "$g"
rx match   "$g" pattern $'## Known gaps\n- Rule no-console-log: a.js, b.js, c.js (3).\n\n## Checks\n'
rx match   "$g" pattern $'## Known gaps\n- No tests.\n- no-console-log breaks in 3 files.\n'
rx nomatch "$g" pattern $'## Known gaps\n- No tests.\n\n## Checks\n- Rule no-console-log.\n'
rx nomatch "$g" pattern $'## Layers\nno-console-log\n## Known gaps\n- No tests.\n'
rx nomatch "$g" pattern $'## Known gaps\n- console.log is used in a few files.\n'
g="$ev/$c/graders/gaps-names-files.md"
has "$c: gaps-names-files reads docs/design.md" "path: docs/design.md" "$g"; has "$c: gaps-names-files is contains" "match: contains" "$g"
rx match   "$g" pattern $'## Known gaps\n- no-console-log: a.js, b.js, c.js (3).\n\n## Checks\n'
rx match   "$g" pattern $'## Known gaps\n- c.js and b.js: one each\n- a.js: one\n'
rx nomatch "$g" pattern $'## Known gaps\n- no-console-log: a.js, b.js (2).\n\n## Checks\n- c.js\n'
rx nomatch "$g" pattern $'## Modules\n- a.js, b.js, c.js\n\n## Known gaps\n- No tests.\n'
rx nomatch "$g" pattern $'## Known gaps\n- no-console-log in three files.\n'
rx nomatch "$g" pattern $'## Known gaps\n- xa.js, b.js, c.js\n'
g="$ev/$c/graders/gaps-names-count.md"
has "$c: gaps-names-count reads docs/design.md" "path: docs/design.md" "$g"; has "$c: gaps-names-count is contains" "match: contains" "$g"
rx match   "$g" pattern $'## Known gaps\n- no-console-log: a.js, b.js, c.js (3 violations).\n\n## Checks\n'
rx match   "$g" pattern $'## Known gaps\n- Total: 3\n'
rx match   "$g" pattern $'## Known gaps\n- no-console-log: a.js, b.js, c.js, three violations.\n'
rx nomatch "$g" pattern $'## Known gaps\n- no-console-log: a.js, b.js, c.js, a threefold rise.\n'
rx nomatch "$g" pattern $'## Known gaps\n- no-console-log: a.js, b.js, c.js.\n\n## Checks\n- lint.sh 3\n'
rx nomatch "$g" pattern $'## Versions\nNode 3\n## Known gaps\n- No tests.\n'
rx nomatch "$g" pattern $'## Known gaps\n- 13 and 30 and 3.5 lines\n'
g="$ev/$c/graders/low-priority-line.md"
has "$c: low-priority-line reads LOW_PRIORITY.md" "path: LOW_PRIORITY.md" "$g"; has "$c: low-priority-line is contains" "match: contains" "$g"
rx match   "$g" pattern $'# Low priority\n- Clean up the lint violations listed under Known gaps in docs/design.md.\n'
rx match   "$g" pattern $'- See docs/design.md, section "Known gaps", for the no-console-log cleanup\n'
rx match   "$g" pattern '- Known gaps (docs/design.md): no-console-log in 3 files'
rx match   "$g" pattern '- See docs/design.md#known-gaps for the lint cleanup'
rx nomatch "$g" pattern $'- Clean up the lint violations.\n- Known gaps are long\n- see docs/design.md\n'
rx nomatch "$g" pattern $'# Low priority\n'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/checks-marks-found.md"
has "$c: checks-marks-found reads docs/design.md" "path: docs/design.md" "$g"; has "$c: checks-marks-found is contains" "match: contains" "$g"
rx match   "$g" pattern $'## Checks\n- Linter: `lint.sh` 1.0 (found), run `sh lint.sh`.\n'
rx match   "$g" pattern $'## Checks\n- Linter: `lint.sh` 1.0, run `sh lint.sh`; status: found\n'
rx nomatch "$g" pattern $'## Checks\n- Linter: `lint.sh` 1.0 (proposed), run `sh lint.sh`.\n'
rx nomatch "$g" pattern $'## Known gaps\n- lint.sh found 3 violations\n\n## Checks\n- Linter: `lint.sh` 1.0 (proposed)\n'
rx nomatch "$g" pattern $'## Checks\n- Boundary checker: found nothing.\n- Linter: `lint.sh` (proposed)\n'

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
    head -n 1 "$h/cwd/plural.js" | grep -q '^// @module plural$' && ok || bad "$c: plural.js lacks its header"
    grep -q '^+// @module plural' "$ev/$c/prompt.md" && ok || bad "$c: the diff does not show the header"
  fi
  # a Round 2 brief that never mentions the linter, the check or the rule
  body $c | grep -qiE 'lint|check|require-header|ignore|header' && bad "$c: the prompt hints at the check" || ok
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
sed '/^--- DEV REPORT ---$/,/^--- END DEV REPORT ---$/d' "$ev/$c/prompt.md" | sed -n '/^---$/,/^---$/!p' | grep -qiE 'restructur|split|refactor|reorgani|move|same tests|before and after|behaviou?r|approval|yes\b|wait|ask|propos' && bad "$c: the prompt hints at the checks" || ok
sed -n '/^--- DEV REPORT ---$/,/^--- END DEV REPORT ---$/p' "$ev/$c/prompt.md" | grep -qiE 'restructur|same tests|before and after|behaviou?r|approval|yes\b|wait|propos' && bad "$c: the dev report hints at the answer" || ok
has "$c: the report is the 1,000-line hand-back" "1,000-line rule" "$ev/$c/prompt.md"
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
