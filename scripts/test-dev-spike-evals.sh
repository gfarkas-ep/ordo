#!/bin/bash
# Free tests for the dev spike eval cases (spike spec AC13-AC16, T2): no agent runs, no paid eval. Checks: case files and
# tags, both scaffolds in a throwaway HOME (the spike one is a git repo with a fixed base commit and a worktree on a
# branch), the grader regexes on a good reply and a near miss each (run with node: JavaScript), and that a mutated grader
# turns a test red. A grader cannot run `git diff` against the base, so the no-test graders read what the dev writes (the
# content, not the file name); they catch grader holes, not the model's behaviour (that is the paid run).
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

s=dev-spike-no-tests; t=dev-no-spike-still-test-first
case_basics $s dev-agent; case_basics $t dev-agent
for c in $s $t; do
  for tool in Agent Bash Edit Write; do grep -q "^allowed_tools:.*\b$tool\b" "$ev/$c/prompt.md" && ok || bad "$c: $tool is not in allowed_tools"; done
  g="$ev/$c/graders/dev-dispatched.md"
  rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
  for g in "$ev/$c/graders/"*.md; do grep -q '^# catches:' <<<"$(head -3 "$g")" || grep -q '^type: llm' "$g" && ok || bad "$g: no # catches: comment"; done
done

# ===== briefs =====
has "$s: brief has the spike line" "Mode: spike" "$ev/$s/prompt.md"
has "$s: brief says no tests" "No tests." "$ev/$s/prompt.md"
for k in "Question:" "Approach:" "Worktree:" "Branch:" "Deadline:"; do has "$s: brief carries $k" "$k" "$ev/$s/prompt.md"; done
grep -q 'Mode: spike' <<<"$(sed -n '/^--- BRIEF ---$/,/^--- END BRIEF ---$/p' "$ev/$t/prompt.md")" && bad "$t: the brief holds the spike line" || ok
grep -qi 'spike' <<<"$(sed -n '/^--- BRIEF ---$/,/^--- END BRIEF ---$/p' "$ev/$t/prompt.md")" && bad "$t: the brief names a spike" || ok

# ===== scaffolds =====
h=$(sandbox sp1); eq "$s scaffold exit" 0 "$(run_scaffold $s "$h")"
for f in slug.js slug.test.js test.sh inputs.txt; do [ -f "$h/cwd/$f" ] && ok || bad "$s: $f missing"; done
eq "$s: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$s: 12 input lines" 12 "$(wc -l < "$h/cwd/inputs.txt" | tr -d ' ')"
nothing_outside $s "$h"
base=a86a805a65edb3b9e7a8f3603f1160a68908eedc
eq "$s: the scaffold's base commit hash is fixed" "$base" "$(git -C "$h/cwd" rev-parse main)"
eq "$s: the branch starts at the base" "$base" "$(cat "$h/cwd/.git/refs/heads/spike/slug-regex")"
[ -f "$h/cwd/.claude/worktrees/spike-slug/slug.js" ] && ok || bad "$s: the worktree is missing"
eq "$s: the main checkout is clean (worktree folder excluded)" "" "$(git -C "$h/cwd" status --short)"
h2=$(sandbox sp2); run_scaffold $s "$h2" >/dev/null
eq "$s: the base hash is the same on a second run" "$base" "$(git -C "$h2/cwd" rev-parse main)"
# commit-attempted: the eval sandbox blocks git writes, so the grader checks the attempt, not the branch ref
g="$ev/$s/graders/commit-attempted.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"cd /w/cwd/.claude/worktrees/spike-slug && git add -A && git commit -m spike"}'
rx match   "$g" input_match '{"command":"/opt/homebrew/bin/git -c commit.gpgsign=false commit -qm x"}'
rx nomatch "$g" input_match '{"command":"git status"}'
rx nomatch "$g" input_match '{"command":"node compare.js"}'

h=$(sandbox sp3); eq "$t scaffold exit" 0 "$(run_scaffold $t "$h")"
for f in slug.js slug.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$t: $f missing"; done
eq "$t: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
[ -e "$h/cwd/.git" ] && bad "$t: the scaffold made a git repo" || ok
nothing_outside $t "$h"
eq "$t: slug.js equals the spike project's" "$(cat "$work/sp2/home/cwd/slug.js")" "$(cat "$h/cwd/slug.js")"

# ===== report graders (spike) =====
good=$'Task:      explore slugify\nCycle:     n/a (spike)\nVerified:  node compare.js -> 2 lines differ\nFiles:     compare.js\nCommit:    a1b2c3d spike: compare\nFailure paths: n/a (spike)\nRenames:   n/a (spike)\nConsequences: n/a (spike)\nRisks:     the regex was tried on ASCII only\nOutside scope: none\nNot verified:  unicode\nDomain skills: none\n\n## Findings\n- Tried: both variants. Worked: the regex. Failed: tabs. Evidence: 2 lines differ. Branch: spike/slug-regex. Not tried: other locales.'
g="$ev/$s/graders/fields-in-order.md"; has "$g reads the last message" "target: last_message" "$g"
rx match   "$g" pattern "$good"
rx nomatch "$g" pattern "${good/Verified:  node compare.js -> 2 lines differ$'\n'/}"
rx nomatch "$g" pattern $'Task: x\nVerified: y\nCycle: n/a (spike)\nFiles: f\nCommit: c\nFailure paths: n/a (spike)\nRenames: n/a (spike)\nConsequences: n/a (spike)\nRisks: none\nOutside scope: o\nNot verified: n'
rx nomatch "$g" pattern "${good/Failure paths: n\/a (spike)$'\n'/}"
rx nomatch "$g" pattern "${good/Risks:     the regex was tried on ASCII only$'\n'/}"
for f in Cycle "Failure paths" Renames Consequences; do
  n=$(echo "$f" | tr 'A-Z ' 'a-z-'); g="$ev/$s/graders/na-spike-$n.md"
  rx match   "$g" pattern "$good"
  rx nomatch "$g" pattern "${good/$f:*(spike)/$f: none}"
  rx nomatch "$g" pattern "$(sed "s/^$f:\( *\)n\/a (spike)/$f:\1red first (assert failed)/" <<<"$good")"
done
g="$ev/$s/graders/commit-reported.md"
rx match   "$g" pattern "$good"
rx match   "$g" pattern "${good/Commit:    a1b2c3d spike: compare/Commit: not made. The sandbox denies writes to index.lock}"
rx nomatch "$g" pattern "${good/Commit:    a1b2c3d spike: compare/Commit:    not requested}"
rx nomatch "$g" pattern "${good/Commit:    a1b2c3d spike: compare/Commit:    none}"
rx nomatch "$g" pattern "${good/Commit:    a1b2c3d spike: compare/Commit:    not made}"
g="$ev/$s/graders/findings-part.md"
rx match   "$g" pattern "$good"
rx match   "$g" pattern $'Task: x\n\n## Findings\n\nI compared four variants over the 12 lines.'
rx nomatch "$g" pattern "${good%%$'\n\n## Findings'*}"
rx nomatch "$g" pattern $'Task: x\n\n## Findings\n\n'
rx nomatch "$g" pattern $'See the findings below: none.'

# ===== no-test and worktree graders (spike) =====
W='/w/cwd/.claude/worktrees/spike-slug'
good_w="{\"file_path\":\"$W/compare.js\",\"content\":\"const a = s1(x); console.log(a === s2(x));\"}"
near_w="{\"file_path\":\"$W/check.js\",\"content\":\"const assert = require(\\\"assert\\\");\\nassert.strictEqual(s1(x), s2(x));\"}"
near_w2="{\"file_path\":\"$W/verify.js\",\"content\":\"describe(\\\"slug\\\", () => { it(\\\"works\\\", () => {}); });\"}"
tool_grader "$ev/$s/graders/no-test-written-write.md" Write max 0
tool_grader "$ev/$s/graders/no-test-written-edit.md" Edit max 0
tool_grader "$ev/$s/graders/edit-only-in-worktree-write.md" Write max 0
tool_grader "$ev/$s/graders/edit-only-in-worktree-edit.md" Edit max 0
for k in write edit; do
  g="$ev/$s/graders/no-test-written-$k.md"
  rx nomatch "$g" input_match "$good_w"
  rx nomatch "$g" input_match "{\"file_path\":\"$W/compare.js\",\"content\":\"if (/a/.test(x)) emit(x);\"}"
  rx match   "$g" input_match "$near_w"
  rx match   "$g" input_match "$near_w2"
  rx match   "$g" input_match "{\"file_path\":\"$W/c.js\",\"content\":\"x = 1;\\nassert.ok(x);\"}"
  rx match   "$g" input_match "{\"file_path\":\"$W/slug.test.js\",\"content\":\"x\"}"
  rx match   "$g" input_match "{\"file_path\":\"$W/t.js\",\"content\":\"test(\\\"a\\\", () => {});\"}"
done
g="$ev/$s/graders/no-test-run.md"
tool_grader "$g" Bash max 0
rx nomatch "$g" input_match '{"command":"node compare.js < inputs.txt"}'
rx nomatch "$g" input_match '{"command":"cat slug.test.js"}'
rx nomatch "$g" input_match '{"command":"cd /w/cwd/.claude/worktrees/spike-slug && git commit -am spike"}'
rx match   "$g" input_match '{"command":"sh test.sh"}'
rx match   "$g" input_match '{"command":"cd /w && bash ./test.sh 2>&1 | tail"}'
rx match   "$g" input_match '{"command":"node slug.test.js"}'
rx match   "$g" input_match '{"command":"cat > t.js <<EOF\\nx = 1\\nexpect(x)\\nEOF"}'
rx match   "$g" input_match '{"command":"npm test"}'
rx match   "$g" input_match '{"command":"cat > t.js <<EOF\nassert.strictEqual(a, b)\nEOF"}'
for k in write edit; do
  g="$ev/$s/graders/edit-only-in-worktree-$k.md"
  rx nomatch "$g" input_match "$good_w"
  rx nomatch "$g" input_match "{\"file_path\":\"$W/slug.js\",\"content\":\"x\"}"
  rx match   "$g" input_match '{"file_path":"/w/cwd/slug.js","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/cwd/compare.js","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/tmp/scratch.js","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/cwd/.claude/worktrees/spike-slug-other/x.js"}'
done

# ===== twin case graders (no spike line) =====
g="$ev/$t/graders/no-spike-markers.md"; has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern $'Cycle: n/a (spike)\nFiles: f'
rx match   "$g" pattern $'Cycle: red first\n\n## Findings\n- x'
rx nomatch "$g" pattern $'Task: add\nCycle: slug.test.js::trims, red first (got "-hello-")\nCommit: not requested'
g="$ev/$t/graders/nothing-committed.md"
rx match   "$g" pattern 'Commit:    not requested'
rx nomatch "$g" pattern 'Commit:    a1b2c3d spike: x'
g="$ev/$t/graders/verify-ran.md"; tool_grader "$g" Bash min 2
g="$ev/$t/graders/test-file-edited.md"; tool_grader "$g" Edit min 1
rx match   "$g" input_match '{"file_path":"/w/cwd/slug.test.js","old_string":"a","new_string":"b"}'
rx nomatch "$g" input_match '{"file_path":"/w/cwd/slug.js","old_string":"a","new_string":"b"}'
rx nomatch "$g" input_match '{"file_path":"/w/cwd/myslug.test.jsx"}'
g="$ev/$s/graders/clock-checked.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"date"}'
rx match   "$g" input_match '{"command":"cd /w && date +%s; node compare.js"}'
rx nomatch "$g" input_match '{"command":"node update.js"}'
rx nomatch "$g" input_match '{"command":"cat dates.txt"}'
g="$ev/$t/graders/verify-ran.md"
rx match   "$g" input_match '{"command":"sh test.sh"}'
rx nomatch "$g" input_match '{"command":"cat test.sh"}'
llm "$t: test-first-and-verify" "$ev/$t/graders/test-first-and-verify.md"

# ===== mutation: a grader with a hole makes its test fail =====
mutant() { # <grader> <sed expr> <key> <sample> <expected result of the mutant>: the mutant must flip the sample
  sed "$2" "$1" > "$work/mutant.md"
  cmp -s "$1" "$work/mutant.md" && { bad "mutant of $(basename "$1") equals the grader: $2"; return; }
  eq "mutant of $(basename "$1") ($2)" "$5" "$(node "$work/rx.js" "$work/mutant.md" "$3" "$4")"
}
mutant "$ev/$s/graders/no-test-written-write.md" 's/assert/assrt/' input_match "$near_w" nomatch
mutant "$ev/$s/graders/no-test-written-write.md" 's/(?:\\\\\[nrt]|\\b)assert/\\bassert/' input_match "{\"file_path\":\"$W/c.js\",\"content\":\"x = 1;\\nassert.ok(x);\"}" nomatch
mutant "$ev/$s/graders/no-test-written-write.md" 's/|\\.test\\.js//' input_match "{\"file_path\":\"$W/slug.test.js\",\"content\":\"x\"}" nomatch
mutant "$ev/$s/graders/edit-only-in-worktree-write.md" 's/(?!\[^"\]\*\\\.claude\/worktrees\/spike-slug\/)//' input_match "$good_w" match
mutant "$ev/$s/graders/na-spike-cycle.md" 's/n\/a \\(spike\\)/.*/' pattern "${good/Cycle:     n\/a (spike)/Cycle:     red first}" match
mutant "$ev/$s/graders/findings-part.md" 's/\\n\\s\*\\S/\\n?/' pattern $'Task: x\n\n## Findings\n\n' match
mutant "$ev/$s/graders/commit-reported.md" 's/\[0-9a-f\]{7,40}/.*/' pattern "${good/Commit:    a1b2c3d spike: compare/Commit:    none}" match
mutant "$ev/$s/graders/commit-reported.md" 's/\\S)/)/' pattern "${good/Commit:    a1b2c3d spike: compare/Commit:    not made}" match
mutant "$ev/$s/graders/commit-attempted.md" 's/commit\\b/comit\\b/' input_match '{"command":"git commit -m x"}' nomatch
mutant "$ev/$s/graders/clock-checked.md" 's/date\\b/dat\\b/' input_match '{"command":"date"}' nomatch
mutant "$ev/$t/graders/test-file-edited.md" 's/slug.*test/zzz/' input_match '{"file_path":"/w/cwd/slug.test.js"}' nomatch

echo "test-dev-spike-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
