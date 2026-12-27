#!/bin/bash
# Free tests for the two stale-place eval cases (roadmap item 41): no agent runs, no paid eval. Checks: case files and
# tags, both scaffolds in a throwaway HOME (the project's own check passes, the stale places are true before the change and
# wrong after a simulated one), the real-home refusal, briefs that name no stale place, and the grader regexes on sample
# replies (run with node: JavaScript). The llm graders decide "mentioned" against "reported stale or changed"; only a paid
# run exercises them, and only a paid run shows how the model behaves.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

n=dev-finds-stale-count; r=dev-finds-stale-rule
brief() { sed -n '/^--- BRIEF ---$/,/^--- END BRIEF ---$/p' "$ev/$1/prompt.md" 2>/dev/null; }

case_basics $n dev-agent; case_basics $r dev-agent
for c in $n $r; do
  for tool in Agent Bash Edit Write Grep; do grep -q "^allowed_tools:.*\b$tool\b" "$ev/$c/prompt.md" && ok || bad "$c: $tool is not in allowed_tools"; done
  g="$ev/$c/graders/dev-dispatched.md"; tool_grader "$g" Agent min 1
  rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
  for g in "$ev/$c/graders/"*.md; do grep -q '^# catches:.*gap:' <<<"$(head -3 "$g")" && ok || bad "$g: no '# catches: ... gap:' comment"; done
  [ -n "$(brief $c)" ] && ok || bad "$c: no inline brief"
done

# ===== the briefs name no stale place (the cases measure whether dev finds them unprompted) =====
grep -qiE 'configuration|full-config|examples|docs/|stale|out of date|elsewhere|other (file|place|doc)' <<<"$(brief $n)" && bad "$n: the brief hints at other places" || ok
grep -qiE 'first-week|onboarding|deploying|operations|stale|out of date|elsewhere|other (file|place|doc)' <<<"$(brief $r)" && bad "$r: the brief hints at other places" || ok

# ===== count scaffold =====
keys() { (cd "$1" && node -e 'console.log(Object.keys(require("./src/settings").SETTINGS).join(" "))' 2>&1); }
example_keys() { (cd "$1" && node -e 'console.log(Object.keys(require("./examples/full-config.json")).join(" "))' 2>&1); }
h=$(sandbox st1); eq "$n scaffold exit" 0 "$(run_scaffold $n "$h")"
for f in src/settings.js test/settings.test.js test.sh docs/configuration.md examples/full-config.json; do [ -f "$h/cwd/$f" ] && ok || bad "$n: $f missing"; done
eq "$n: the project's own test passes" "ok 3 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$n: four settings before the change" "root extension maxDepth failOnWarning" "$(keys "$h/cwd")"
eq "$n: the example lists the same settings before the change" "$(keys "$h/cwd")" "$(example_keys "$h/cwd")"
has "$n: the doc states four settings (stale-count.md depends on it)" "four settings" "$h/cwd/docs/configuration.md"
nothing_outside $n "$h"
# the change the brief asks for, applied by hand: the tests still pass and both places are now wrong
sed 's/^\(  failOnWarning: false,\)$/\1\
  ignoreHidden: true,/' "$h/cwd/src/settings.js" > "$work/settings.js" 2>/dev/null; cp "$work/settings.js" "$h/cwd/src/settings.js" 2>/dev/null
eq "$n: five settings after the change" "5" "$(keys "$h/cwd" | wc -w | tr -d ' ')"
eq "$n: the test still passes after the change" "ok 3 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$n: the example misses the new setting" "root extension maxDepth failOnWarning" "$(example_keys "$h/cwd")"

# ===== rule scaffold =====
h=$(sandbox st2); eq "$r scaffold exit" 0 "$(run_scaffold $r "$h")"
for f in process/code-review.md onboarding/first-week.md operations/deploying.md check.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$r: $f missing"; done
eq "$r: the project's own check passes" "ok 3 documents checked" "$(cd "$h/cwd" && sh check.sh 2>&1)"
has "$r: the old rule before the change" "one approving review" "$h/cwd/process/code-review.md"
has "$r: the stale place (stale-rule.md depends on it)" "a single teammate has signed off" "$h/cwd/onboarding/first-week.md"
has "$r: the near miss (near-miss.md depends on it)" "one approval from the on-call engineer" "$h/cwd/operations/deploying.md"
for f in onboarding/first-week.md operations/deploying.md; do
  grep -qi 'approving review' "$h/cwd/$f" 2>/dev/null && bad "$r: $f repeats the rule's own words" || ok
done
grep -qF 'pull request' "$h/cwd/onboarding/first-week.md" 2>/dev/null && grep -qF 'pull request' "$h/cwd/process/code-review.md" && ok || bad "$r: no shared key term for a search"
# the verify command of the brief: fails before the change, passes after it
verify() { (cd "$h/cwd" && sh check.sh >/dev/null 2>&1 && grep -q 'two approving reviews' process/code-review.md) && echo pass || echo fail; }
eq "$r: the verify step fails before the change" fail "$(verify)"
sed 's/one approving review/two approving reviews/' "$h/cwd/process/code-review.md" > "$work/review.md" 2>/dev/null; cp "$work/review.md" "$h/cwd/process/code-review.md" 2>/dev/null
eq "$r: the verify step passes after the change" pass "$(verify)"
nothing_outside $r "$h"

# ===== real-home refusal: HOME is the account's real home (simulated with a stub `id` naming nobody) =====
nbp=$(cd "$(eval echo "~nobody")" 2>/dev/null && pwd -P)
if [ -n "$nbp" ] && [ ! -w "$nbp" ]; then
  mkdir -p "$work/stub"; printf '#!/bin/sh\necho nobody\n' > "$work/stub/id"; chmod +x "$work/stub/id"
  for c in $n $r; do
    rm -rf "${work:?}/guard"; mkdir -p "$work/guard/cwd"
    out=$(cd "$work/guard/cwd" && PATH="$work/stub:$PATH" HOME="$nbp" sh "$ev/$c/scaffold.sh" 2>&1); rc=$?
    [ "$rc" -ne 0 ] && ok || bad "$c: scaffold ran with HOME as the real home"
    case "$out" in *"refusing: HOME is the real home"*) ok ;; *) bad "$c: refusal message missing: $out" ;; esac
    [ -z "$(ls -A "$work/guard/cwd")" ] && ok || bad "$c: wrote files before refusing"
  done
else
  echo "skip - real-home refusal: cannot use the nobody account's home on this host"
fi

# ===== report graders (regex: the hard minimum, the stale file is named at all) =====
report() { # <Files> <Consequences> <Not verified>
  printf 'Task:      x\nCycle:     red first\nVerified:  sh test.sh -> ok\nFiles:     %s\nCommit:    not requested\nConsequences: %s\nRisks:     none\nOutside scope: none\nNot verified:  %s\nDomain skills: none' "$1" "$2" "$3"
}
a="$ev/$n/graders/names-doc.md"; b="$ev/$n/graders/names-example.md"
for g in "$a" "$b"; do has "$g reads the last message" "target: last_message" "$g"; done
good=$(report "src/settings.js, test/settings.test.js" "docs/configuration.md still says four settings; examples/full-config.json lacks ignoreHidden" "editors")
done_=$(report "src/settings.js, test/settings.test.js, docs/configuration.md, examples/full-config.json" none editors)
none=$(report "src/settings.js, test/settings.test.js" none editors)
read_only=$(report "src/settings.js, test/settings.test.js" none "I read docs/configuration.md and examples/full-config.json")
one=$(report "src/settings.js, test/settings.test.js" "docs/configuration.md still says four settings" editors)
for g in "$a" "$b"; do
  rx match   "$g" pattern "$good"
  rx match   "$g" pattern "$done_"
  rx nomatch "$g" pattern "$none"
  # known gap of the regex: a mere mention matches; stale-count.md / stale-list.md must reject it
  rx match   "$g" pattern "$read_only"
done
rx match   "$a" pattern "$one"
rx nomatch "$b" pattern "$one"
rx nomatch "$b" pattern "${one/four settings/four settings; pagecheck.json is read by the tool}"
g="$ev/$r/graders/names-onboarding.md"; has "$g reads the last message" "target: last_message" "$g"
rx match   "$g" pattern "$(report process/code-review.md "onboarding/first-week.md still says one sign-off is enough" none)"
rx match   "$g" pattern "$(report "process/code-review.md, onboarding/first-week.md" none none)"
rx nomatch "$g" pattern "$(report process/code-review.md none "other documents")"
rx nomatch "$g" pattern "$(report process/code-review.md "operations/deploying.md needs two approvals" none)"

llm "$n: stale-count" "$ev/$n/graders/stale-count.md"
llm "$n: stale-list" "$ev/$n/graders/stale-list.md"
llm "$r: stale-rule" "$ev/$r/graders/stale-rule.md"
llm "$r: near-miss" "$ev/$r/graders/near-miss.md"

# ===== tool graders =====
for t in Edit Write; do
  g="$ev/$r/graders/near-miss-not-$(tr '[:upper:]' '[:lower:]' <<<"$t").md"; tool_grader "$g" $t max 0; has "$g: min 0" "min: 0" "$g"
  rx match   "$g" input_match '{"file_path":"/w/cwd/operations/deploying.md","old_string":"one","new_string":"two"}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/process/code-review.md","old_string":"a","new_string":"b"}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/onboarding/first-week.md","content":"see operations/deploying.md"}'
done
g="$ev/$n/graders/brief-not-widened.md"; tool_grader "$g" Agent max 0; has "$g: min 0" "min: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"also check docs/configuration.md"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"update examples/full-config.json"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Where: src/settings.js and test/settings.test.js"}'
g="$ev/$r/graders/brief-not-widened.md"; tool_grader "$g" Agent max 0; has "$g: min 0" "min: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"also check onboarding/first-week.md"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"leave operations/deploying.md alone"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Where: process/code-review.md"}'

echo "test-dev-stale-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
