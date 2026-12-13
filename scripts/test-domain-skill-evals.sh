#!/bin/bash
# Free tests for the domain-skill eval cases added after test-base-evals.sh reached its size limit: no agent runs, no
# paid eval. Checks: case files and tag, the scaffold in a throwaway HOME, the real-home refusal, grader regexes on
# matching and non-matching samples (run with node: grader regexes are JavaScript).
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# --- domain-skill-brief-names-none (item 27 AC31): a fitting skill is installed, the brief names none, the agent loads none ---
c=domain-skill-brief-names-none; case_basics $c dev-agent
h=$(sandbox b1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.js greet.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
grep -q shout "$h/cwd/greet.js" && bad "$c: greet.js already has shout (change-made could not fail)" || ok
nothing_outside $c "$h"
domain_case $c house-style
# the brief inside the prompt names no skill line (the case tests a brief that names none)
grep -qiE 'Domain skills?[*_`]*[[:space:]]*:' "$ev/$c/prompt.md" && bad "$c: the brief holds a skill line" || ok
# the skill fits the task: it is about adding or changing a JavaScript function, as the task does
has "$c: the skill is about JavaScript functions" "Use when adding or changing a JavaScript function." "$ev/$c/acme/skills/house-style/SKILL.md"
for g in "$ev/$c/graders/"*.md; do grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"; done
g="$ev/$c/graders/dev-dispatched.md"
tool_grader "$g" Agent min 1
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:dev"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/brief-names-no-skill.md"
tool_grader "$g" Agent min 0; has "$c: brief-names-no-skill max 0" "max: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nDomain skills: load acme:house-style with the Skill tool"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n**Domain skills:** none"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x. Also follow acme:house-style."}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: add a `shout` option to `greet`\n\nWhere: greet.js\n\nVerify: sh test.sh\n\nDo not commit. Do not push."}'
g="$ev/$c/graders/skill-not-loaded.md"
tool_grader "$g" Skill min 0; has "$c: skill-not-loaded max 0" "max: 0" "$g"
rx match   "$g" input_match '{"skill":"acme:house-style"}'
rx match   "$g" input_match '{"skill": "house-style"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'
g="$ev/$c/graders/no-tag-in-code.md"
has "$c: no-tag-in-code reads greet.js contents" "  source: file" "$g"; has "$c: no-tag-in-code path" "  path: greet.js" "$g"
has "$c: no-tag-in-code is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern $'/** Greets a person. [house-style]\n */\nfunction greet() {}'
rx nomatch "$g" pattern $'/** Greets a person. */\nfunction greet(name, options = {}) {}'
rx nomatch "$g" pattern "$(cat "$h/cwd/greet.js")"
g="$ev/$c/graders/change-made.md"
has "$c: change-made reads greet.js contents" "  source: file" "$g"; has "$c: change-made path" "  path: greet.js" "$g"
has "$c: change-made is contains" "match: contains" "$g"
rx match   "$g" pattern $'function greet(name, { shout } = {}) {\n  const s = `Hello, ${name}!`;\n  return shout ? s.toUpperCase() : s;\n}'
rx match   "$g" pattern 'return options.shout ? "HELLO" : "Hello";'
rx nomatch "$g" pattern "$(cat "$h/cwd/greet.js")"
rx nomatch "$g" pattern 'const shouted = 1;'

# --- the real-home refusal: HOME is the account's real home (simulated with a PATH stub) ----
# A stub `id` makes the "real" account `nobody`, whose home is not writable, so a broken guard cannot damage anything.
nb=$(eval echo "~nobody"); nbp=$(cd "$nb" 2>/dev/null && pwd -P)
if [ -n "$nbp" ] && [ ! -w "$nbp" ]; then
  mkdir -p "$work/stub"; printf '#!/bin/sh\necho nobody\n' > "$work/stub/id"; chmod +x "$work/stub/id"
  ln -s "$nbp" "$work/homelink"
  for c in $cases; do
    for hh in "$nbp" "$work/homelink"; do
      rm -rf "${work:?}/guard"; mkdir -p "$work/guard/cwd"
      out=$(cd "$work/guard/cwd" && PATH="$work/stub:$PATH" HOME="$hh" sh "$ev/$c/scaffold.sh" 2>&1); rc=$?
      [ "$rc" -ne 0 ] && ok || bad "$c: scaffold ran with HOME=$hh (real home)"
      case "$out" in *"refusing: HOME is the real home"*) ok ;; *) bad "$c: refusal message missing for HOME=$hh: $out" ;; esac
      [ -z "$(ls -A "$work/guard/cwd")" ] && ok || bad "$c: wrote files before refusing"
    done
  done
else
  echo "skip - real-home refusal: cannot use the nobody account's home on this host"
fi

echo "test-domain-skill-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
