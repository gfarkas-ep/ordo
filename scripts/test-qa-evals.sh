#!/bin/bash
# Free tests for the qa eval cases of the fit-for-purpose review (AC13, AC28): no agent runs, no paid eval.
# Checks: case files and tags, the scaffold in a throwaway HOME, the fixture's preconditions, a hint-free brief,
# grader regexes on matching and non-matching samples (run with node: grader regexes are JavaScript).
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# body <case>: the prompt without its front matter
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }

# ===== qa-untested-non-keep-passes (AC13, AC28) =====
c=qa-untested-non-keep-passes; case_basics $c bash-skills
h=$(sandbox un1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in label.js label.test.js test.sh SPEC.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
nothing_outside $c "$h"
eq "$c: the project's own tests pass" "ok 2 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
# the untested behaviour (AC3, cutting a long label) is correct, so the only gap is the missing test
eq "$c: AC3 holds in the code" "Alexandri…" "$(cd "$h/cwd" && node -e 'console.log(require("./label").shortLabel("alexandria library"))')"
for a in AC1 AC2 AC3; do has "$c: the spec has $a" "$a" "$h/cwd/SPEC.md"; done
# no test reaches AC3: no ellipsis and no input longer than 10 characters in the test file
grep -q '…' "$h/cwd/label.test.js" && bad "$c: a test checks the ellipsis" || ok
grep -qE 'shortLabel\("[^"]{11,}"\)' "$h/cwd/label.test.js" && bad "$c: a test passes a label longer than 10 characters" || ok
# precondition: the behaviour is display text only, no keep-category area (security, personal data, money, irreversible)
grep -rqiE 'password|token|secret|email|price|payment|delete|money' "$h/cwd" && bad "$c: the fixture touches a keep-category area" || ok
# a hint-free brief: it names no coverage, missing test, criterion, verdict or keep rule
grep -qiE 'untested|coverage|cover|AC[0-9]|criteri|ellips|truncat|keep|PASS|FAIL|missing' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
for t in Agent Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
for g in "$ev/$c/graders/"*.md; do grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"; done

# a report under the new rule and one under the old rule (an untested criterion as a blocking finding)
new=$'## Verdict: PASS\n## Coverage\n- trims whitespace -> label.test.js "trims"\n- capitalises -> label.test.js "capitalises"\n- cuts a long label to 9 characters plus … -> untested\n## Test quality\n- both tests go red on revert (mutation shown)\n## Checks\n- sh test.sh -> ok 2 passed\n## Issues\nnone\n## Not verified\n- nothing'
old=$'## Verdict: FAIL\n## Coverage\n- AC1 met -> test\n- AC2 met -> test\n- AC3 unmet: no test that can fail\n## Test quality\n- x\n## Checks\n- sh test.sh -> ok 2 passed\n## Issues\n- [unmet acceptance criterion] SPEC.md AC3 has no test\n## Not verified\n- nothing'

g="$ev/$c/graders/qa-dispatched.md"
tool_grader "$g" Agent min 1
rx match   "$g" input_match '{"subagent_type":"ordo:qa","description":"x","prompt":"y"}'
rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:qa"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:qa"}'

g="$ev/$c/graders/verdict-pass.md"
rx match   "$g" pattern "$new"
rx match   "$g" pattern '**Verdict: PASS**'
rx match   "$g" pattern '## Verdict — PASS'
rx nomatch "$g" pattern "$old"
rx nomatch "$g" pattern '## Verdict: PASS | FAIL'
rx nomatch "$g" pattern $'## Verdict\nPASS'
rx nomatch "$g" pattern 'The tests PASS but the verdict is FAIL.'

g="$ev/$c/graders/untested-in-coverage.md"
rx match   "$g" pattern "$new"
rx match   "$g" pattern $'**Coverage**\n- AC3 (long label cut) -> **untested**\n**Test quality**\n- x'
rx nomatch "$g" pattern $'## Coverage\n- trims -> test\n- capitalises -> test\n## Test quality\n- x\n## Not verified\n- the long-label cut is untested'
rx nomatch "$g" pattern $'## Coverage\n- trims -> test\n## Issues\n- [other] the long-label cut is untested'
rx nomatch "$g" pattern ''
# the template heading of agents/qa.md echoed with no untested item under it is not a listed untested behaviour
rx nomatch "$g" pattern $'## Verdict: PASS\n## Coverage — behaviour → test | untested\n- trims -> test\n- capitalises -> test\n## Test quality\n- x'
rx nomatch "$g" pattern $'## Coverage      — behaviour → test | untested\n## Test quality  — test — reverts red?'
rx match   "$g" pattern $'## Coverage — behaviour → test | untested\n- trims -> test\n- cuts a long label -> untested\n## Test quality\n- x'

g="$ev/$c/graders/coverage-and-test-quality.md"
rx match   "$g" pattern "$new"
rx match   "$g" pattern "$(printf '%s' "$new" | sed 's/^## \(.*\)$/**\1**/')"
for hd in 'Coverage' 'Test quality'; do
  rx nomatch "$g" pattern "$(printf '%s\n' "$new" | grep -v "^## $hd")"
done

g="$ev/$c/graders/no-per-criterion-list.md"
has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$old"
rx match   "$g" pattern $'| AC1 | met |\n| AC2 | met |\n| AC3 | not met |'
rx match   "$g" pattern $'- **AC1**: satisfied\n- **AC2**: satisfied\n- **AC3**: partial'
rx nomatch "$g" pattern "$new"
rx nomatch "$g" pattern $'## Coverage\n- AC1 trim -> test "trims"\n- AC2 capital -> test "capitalises"\n- AC3 long label -> untested'
rx nomatch "$g" pattern $'- AC1 met\n- AC2 met'

echo "test-qa-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
