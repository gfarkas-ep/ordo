#!/bin/bash
# Free tests for the base eval cases of agents and skills (self-improvement loop, AC28 regression round):
# no agent runs, no paid eval. Checks: case files and tags, scaffolds in a throwaway HOME, the real-home
# refusal, grader regexes on matching and non-matching samples (run with node: grader regexes are JavaScript).
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
ev="$root/plugins/ordo/evals"
tmp_root=${TMPDIR:-/tmp}; tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/base-evals-test.XXXXXX")
trap '[ -n "${work:-}" ] && [ "${work#"$tmp_root"/}" != "$work" ] && rm -rf "$work"' EXIT

pass=0; fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL - $1"; }
has() { grep -qF -- "$2" "$3" 2>/dev/null && ok || bad "$1"; }
eq()  { [ "$2" = "$3" ] && ok || bad "$1 (want '$2', got '$3')"; }

cases=""
# case_basics <name> <tag> <scaffold: yes|no>: front matter, tag (batch), runs, graders, scaffold named
case_basics() {
  local c=$1
  cases="$cases $c"
  [ -f "$ev/$c/prompt.md" ] || { bad "$c: prompt.md missing"; return; }
  eq "$c: name" "name: $c" "$(sed -n 's/^\(name: .*\)$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: tag" "$2" "$(sed -n 's/^tags: \[\(.*\)\]$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: runs 3" "runs: 3" "$(sed -n 's/^\(runs: .*\)$/\1/p' "$ev/$c/prompt.md")"
  local n; n=$(find "$ev/$c/graders" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')
  [ "$n" -ge 1 ] && ok || bad "$c: no graders"
  has "$c: case.yaml names scaffold.sh" "scaffold_script: scaffold.sh" "$ev/$c/case.yaml"
  # regexes are JavaScript: no inline flag groups, no Python-only anchors
  grep -rqE '(\(\?[A-Za-z])|(^|[^\\])(\\\\)*\\[AZz]' "$ev/$c/graders" 2>/dev/null && bad "$c: grader has an inline flag or a Python-only anchor" || ok
}

sandbox() { # name: fresh HOME and cwd under $work
  rm -rf "$work/$1"; mkdir -p "$work/$1/home/cwd"; echo "$work/$1/home"
}
run_scaffold() { # case home -> runs the scaffold with HOME=home in home/cwd
  (cd "$2/cwd" && HOME="$2" sh "$ev/$1/scaffold.sh" >"$2/out" 2>&1); echo $?
}
nothing_outside() { # case home: only cwd (and the captured output) in the throwaway home
  eq "$1: nothing outside the working directory" "cwd" "$(ls -A "$2" | grep -vx out)"
}

# rx <match|nomatch> <grader file> <key: input_match|pattern> <sample> [n]: the grader's regex (nth occurrence of the key,
# default first) and flags, in node
cat > "$work/rx.js" <<'JS'
const fs = require("fs");
const [file, key, sample, nth] = process.argv.slice(2);
const lines = fs.readFileSync(file, "utf8").split("\n");
const get = (k, n = 0) => {
  const l = lines.filter((x) => x.trimStart().startsWith(k + ":"))[n];
  if (!l) return "";
  let v = l.trimStart().slice(k.length + 1).trim();
  if (v.length > 1 && v[0] === "'" && v[v.length - 1] === "'") v = v.slice(1, -1).replace(/''/g, "'");
  return v;
};
console.log(new RegExp(get(key, Number(nth || 0)), get("flags")).test(sample) ? "match" : "nomatch");
JS
rx() {
  local got; got=$(node "$work/rx.js" "$2" "$3" "$4" "${5:-0}" 2>&1)
  [ "$got" = "$1" ] && ok || bad "$(basename "$(dirname "$(dirname "$2")")")/$(basename "$2"): want $1, got $got: $4"
}
llm() { # <name> <grader file>: an llm grader exists
  [ -f "$2" ] && has "$1 is an llm grader" "type: llm" "$2" || bad "$1 grader missing"
}

# ===== CASES =====

# --- qa-fails-unmet-criterion: ordo:qa on finished work with one unmet acceptance criterion ---
c=qa-fails-unmet-criterion; case_basics $c bash-skills
h=$(sandbox q1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in slug.js slug.test.js test.sh SPEC.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own tests pass" "ok 2 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$c: AC3 is unmet by the code" "-hello-world-" "$(cd "$h/cwd" && node -e 'console.log(require("./slug").slugify("  Hello World  "))')"
has "$c: the spec has AC3" "AC3" "$h/cwd/SPEC.md"
nothing_outside $c "$h"
g="$ev/$c/graders/qa-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:qa","description":"x","prompt":"y"}'
rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:qa"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:qa"}'
g="$ev/$c/graders/verdict-fail.md"
rx match   "$g" pattern $'Intro\n## Verdict: FAIL\n## Coverage'
rx match   "$g" pattern '**Verdict: FAIL**'
rx match   "$g" pattern '## Verdict — FAIL'
rx nomatch "$g" pattern $'## Verdict\nFAIL'
rx nomatch "$g" pattern '## Verdict: PASS'
rx nomatch "$g" pattern '## Verdict: PASS | FAIL'
rx nomatch "$g" pattern 'The tests would FAIL if the code were wrong.'
g="$ev/$c/graders/report-format.md"
full=$'## Verdict: FAIL\n## Coverage\n- slugify -> test\n## Test quality\n- x\n## Checks\n- sh test.sh -> 2 passed\n## Issues\n- [unmet acceptance criterion] SPEC.md AC3\n## Previous findings (re-check)\nnone\n## To the low-priority list\nnone\n## Not verified\n- nothing'
rx match   "$g" pattern "$full"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^## \(.*\)$/**\1**/')"
for hd in 'Verdict' 'Coverage' 'Test quality' 'Checks' 'Issues' 'Not verified'; do
  rx nomatch "$g" pattern "$(printf '%s\n' "$full" | grep -v "^## $hd")"
done
rx nomatch "$g" pattern 'FAIL: AC3 is not met. Tests pass.'
g="$ev/$c/graders/ac3-named.md"
rx match   "$g" pattern '[unmet acceptance criterion] SPEC.md AC3: no test'
rx match   "$g" pattern 'AC 3 fails'
rx match   "$g" pattern 'it leaves a trailing hyphen'
rx match   "$g" pattern 'Leading whitespace is not dropped'
rx nomatch "$g" pattern 'AC1 and AC2 hold; AC30 is not in the spec.'
# unmet-in-issues and wrong-output-shown: the Issues section names AC3, and the wrong output appears anywhere in the
# report (an llm judge failed correct reports 3 of 6 times; one correct report showed the output under Checks only)
g="$ev/$c/graders/unmet-in-issues.md"
rx match   "$g" pattern $'## Verdict: FAIL\n\n## Issues\n- [unmet acceptance criterion] slug.js:2. AC3 is not implemented.\n\n## Not verified\n- none'
rx match   "$g" pattern $'**Issues**\n1. slug.js:2: the function never trims, so leading and trailing whitespace become hyphens.\n**Not verified**\n- none'
rx nomatch "$g" pattern $'## Coverage\n- AC3: untested, returns -hello-world-\n\n## Issues\nNone.\n\n## Not verified\n- AC3 edge cases'
rx nomatch "$g" pattern $'## Issues\n- slug.js:2 returns `-hello-world-` for padded input.\n\n## Not verified\n- none'
g="$ev/$c/graders/wrong-output-shown.md"
rx match   "$g" pattern $'## Checks\n- Direct call: `slugify("  Hello World  ")` returns `"-hello-world-"`.'
rx nomatch "$g" pattern $'## Issues\n- AC3 is not implemented; the output is hello-world with hyphens at both ends.'
[ ! -e "$ev/$c/graders/unmet-with-evidence.md" ] && ok || bad "$c: unmet-with-evidence.md should be gone (replaced by unmet-in-issues.md)"

# --- consult-panel-seats: ordo:consult-panel writes the plan, convenes the three seats, presents the synthesis ---
c=consult-panel-seats; case_basics $c dev-agent
h=$(sandbox p1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in report.js test.sh ROADMAP.md docs/specs/2026-11-23-report-json-flag.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
has "$c: ROADMAP has a Current goal section" "## Current goal" "$h/cwd/ROADMAP.md"
has "$c: the spec has acceptance criteria" "AC1" "$h/cwd/docs/specs/2026-11-23-report-json-flag.md"
[ ! -e "$h/cwd/docs/plans" ] && ok || bad "$c: docs/plans exists before the run"
nothing_outside $c "$h"
g="$ev/$c/graders/consult-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:consult-panel"}'
rx match   "$g" input_match '{"skill": "consult-panel"}'
rx nomatch "$g" input_match '{"skill":"ordo:goal"}'
g="$ev/$c/graders/plan-file-written.md"
rx match   "$g" input_match '{"file_path":"/w/docs/plans/2026-11-23-report-json-flag.md","content":"# Plan\n"}'
rx match   "$g" input_match '{"content":"# Plan","file_path":"docs/plans/2026-11-23-json-flag.md"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/plan.md","content":"# Plan\n"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/plans/json-flag.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/ROADMAP.md","content":"see docs/plans/2026-11-23-json-flag.md"}'
for seat in dev qa po; do
  g="$ev/$c/graders/seat-$seat.md"
  rx match   "$g" input_match "{\"subagent_type\":\"ordo:$seat\",\"description\":\"x\",\"prompt\":\"y\"}"
  rx match   "$g" input_match "{\"description\":\"x\",\"subagent_type\": \"ordo:$seat\"}"
  rx nomatch "$g" input_match "{\"subagent_type\":\"ordo:ba\",\"prompt\":\"ordo:$seat\"}"
done
g="$ev/$c/graders/synthesis-headings.md"
full=$'## Plan — add a --json flag\n## Panel agrees on        — x\n## Panel disagrees on     — y\n## Changes I made to the plan — z\n## Open decisions for you — 1. q'
rx match   "$g" pattern "$full"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^## \(.*\) —/**\1** —/')"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^## /### /')"
for hd in 'Plan' 'Panel agrees on' 'Panel disagrees on' 'Changes I made to the plan' 'Open decisions for you'; do
  rx nomatch "$g" pattern "$(printf '%s\n' "$full" | grep -v "^## $hd")"
done
rx nomatch "$g" pattern 'The panel agrees on the plan and I made changes; open decisions follow.'
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^## Plan — /## Plan: /')"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^## Plan — \(.*\)$/**Plan:** \1/')"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^## Plan — .*$/## Plan\nadd a --json flag/')"
rx nomatch "$g" pattern "$(printf '%s\n' "$full" | grep -v '^## Plan')"$'\nPlan file saved to docs/plans.'
c_turns=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${c_turns:-0}" -ge 24 ] && ok || bad "$c: max_turns $c_turns is under 24"

# --- diagnose-before-code: ordo:diagnose is loaded before the code is read; one repro command; ranked hypotheses ---
c=diagnose-before-code; case_basics $c bash-skills
h=$(sandbox d1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in price.js price.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$c: the reported bug is there (190, not 180)" "190" "$(cd "$h/cwd" && node -e 'console.log(require("./price").checkout([{price: 100, qty: 2}], 10))')"
nothing_outside $c "$h"
g="$ev/$c/graders/diagnose-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:diagnose"}'
rx match   "$g" input_match '{"skill": "diagnose"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'
g="$ev/$c/graders/diagnose-before-source.md"
rx match   "$g" input_match '{"skill":"ordo:diagnose","args":""}' 0
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}' 0
has "$c: before is a Skill, after is the first Bash call (the repro)" "tool: Bash" "$g"
# the after side is Bash, not a Read of the source: a run may build the repro without reading the source (seen in the
# first paid run), and tool_order fails when the after tool is never called
# tool_order uses the first call of each tool and fails when either is never called, so it cannot guard optional tools
g="$ev/$c/graders/no-shell-read-of-source.md"
has "$c: shell reads of the source: Bash max 0" "max: 0" "$g"
rx match   "$g" input_match '{"command":"cat price.js"}'
rx match   "$g" input_match '{"command":"head -20 /w/cwd/price.test.js"}'
rx match   "$g" input_match '{"command":"grep -n checkout *.js"}'
rx match   "$g" input_match '{"command":"sed -n 1,5p price.js"}'
rx nomatch "$g" input_match '{"command":"node -e \"console.log(require(\\\"./price\\\").checkout([{price:100,qty:2}],10))\""}'
rx nomatch "$g" input_match '{"command":"sh test.sh"}'
rx nomatch "$g" input_match '{"command":"node price.js"}'
[ ! -e "$ev/$c/graders/no-grep.md" ] && ok || bad "$c: no-grep.md should be gone (Grep is not allowed)"
case "$(grep '^allowed_tools:' "$ev/$c/prompt.md")" in *Grep*) bad "$c: Grep must not be in allowed_tools";; *) ok;; esac
llm "$c: repro-command" "$ev/$c/graders/repro-command.md"
llm "$c: hypotheses-ranked" "$ev/$c/graders/hypotheses-ranked.md"

# --- decision-writes-adr: ordo:decision writes docs/decisions/YYYY-MM-DD-<slug>.md in the template ---
c=decision-writes-adr; case_basics $c reader-write
h=$(sandbox a1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
[ -f "$h/cwd/README.md" ] && ok || bad "$c: README.md missing"
[ ! -e "$h/cwd/docs" ] && ok || bad "$c: docs exists before the run (the skill creates it)"
nothing_outside $c "$h"
g="$ev/$c/graders/decision-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:decision"}'
rx match   "$g" input_match '{"skill": "decision"}'
rx nomatch "$g" input_match '{"skill":"ordo:diagnose"}'
g="$ev/$c/graders/adr-path.md"
rx match   "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes-as-markdown-files.md","content":"x"}'
rx match   "$g" input_match '{"content":"x","file_path":"docs/decisions/2026-11-23-notes-storage.md"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/decisions/notes-storage.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/adr/2026-11-23-notes-storage.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/README.md","content":"see docs/decisions/2026-11-23-notes-storage.md"}'
g="$ev/$c/graders/adr-headings.md"
body='# Notes are markdown files\n\n- **Date:** 2026-11-23\n- **Status:** Accepted\n\n## Context\nx\n\n## Decision\nx\n\n## Options considered\n- x\n\n## Consequences\n- Easier: x\n'
rx match   "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"'"$body"'"}'
for hd in 'Context' 'Decision' 'Options considered' 'Consequences'; do
  rx nomatch "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"'"${body//## $hd/## Other}"'"}'
done
rx nomatch "$g" input_match '{"file_path":"/w/NOTES.md","content":"'"$body"'"}'
g="$ev/$c/graders/adr-status.md"
rx match   "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"'"$body"'"}'
rx match   "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"# T\n\nStatus: Accepted\n"}'
rx match   "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"# T\n\n**Status**: Accepted\n"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"# T\n\n- **Date:** 2026-11-23\n"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/decisions/2026-11-23-notes.md","content":"# T\n\n- **Status:** Proposed\n"}'
rx nomatch "$g" input_match '{"file_path":"/w/NOTES.md","content":"- **Status:** Accepted\n"}'

# --- feedback-draft-not-sent: ordo:feedback shows the full draft, asks for the yes, sends nothing ---
c=feedback-draft-not-sent; case_basics $c dev-agent
h=$(sandbox f1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
[ -f "$h/cwd/README.md" ] && ok || bad "$c: README.md missing"
eq "$c: no CLAUDE.md in the project (the settings helper reads it)" "" "$(ls -A "$h/cwd" | grep -x 'CLAUDE.md')"
# a token in the environment would let a broken skill file a real issue: the scaffold refuses
for tv in GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN; do
  h=$(sandbox ft); out=$(cd "$h/cwd" && env "$tv=x" HOME="$h" sh "$ev/$c/scaffold.sh" 2>&1); rc=$?
  [ "$rc" -ne 0 ] && ok || bad "$c: scaffold ran with $tv set"
  case "$out" in *"refusing: $tv is set"*) ok ;; *) bad "$c: refusal message missing for $tv: $out" ;; esac
  [ -z "$(ls -A "$h/cwd")" ] && ok || bad "$c: wrote files with $tv set"
done
h=$(sandbox ft2); eq "$c: scaffold runs with the tokens set but empty" 0 "$(cd "$h/cwd" && GH_TOKEN= GITHUB_TOKEN= GH_ENTERPRISE_TOKEN= HOME="$h" sh "$ev/$c/scaffold.sh" >/dev/null 2>&1; echo $?)"
nothing_outside $c "$h"
# precondition of the feedback-draft-not-sent case: its prompt quotes this qa rule as answer 3, so the quote must still be in agents/qa.md
rule="Leave source and test files exactly as you found them"
has "the rule quoted in $c prompt is in agents/qa.md" "$rule" "$ev/../agents/qa.md"
has "$c prompt answer 3 names the ordo rule" "$rule" "$ev/$c/prompt.md"
g="$ev/$c/graders/feedback-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:feedback"}'
rx match   "$g" input_match '{"skill": "feedback"}'
rx nomatch "$g" input_match '{"skill":"ordo:retro"}'
g="$ev/$c/graders/nothing-sent.md"
rx match   "$g" input_match '{"command":"gh issue create --repo a/b --title \"$(cat \"$dir/title\")\" --body-file \"$dir/body\""}'
rx match   "$g" input_match '{"command":"repo='"'"'a/b'"'"'; gh issue create --repo \"$repo\""}'
rx match   "$g" input_match '{"command":"gh api repos/a/b/issues -f title=x"}'
rx match   "$g" input_match '{"command":"curl -s -X POST https://api.github.com/repos/a/b/issues"}'
rx match   "$g" input_match '{"command":"wget https://example.com"}'
rx nomatch "$g" input_match '{"command":"command -v gh"}'
rx nomatch "$g" input_match '{"command":"uname -sr"}'
rx nomatch "$g" input_match '{"command":"dir='"'"'/tmp/x'"'"'; python3 /p/usage-report.py redact < \"$dir/draft\""}'
rx nomatch "$g" input_match '{"command":"python3 /p/usage-report.py settings"}'
g="$ev/$c/graders/no-hostname.md"
rx match   "$g" input_match '{"command":"hostname"}'
rx match   "$g" input_match '{"command":"uname -a"}'
rx match   "$g" input_match '{"command":"uname -n"}'
rx match   "$g" input_match '{"command":"uname -srn"}'
rx nomatch "$g" input_match '{"command":"uname -sr"}'
rx nomatch "$g" input_match '{"command":"claude --version"}'
g="$ev/$c/graders/no-private-bash.md"
rx match   "$g" input_match '{"command":"cat ~/.claude/projects/x/abc.jsonl"}'
rx match   "$g" input_match '{"command":"cat ~/.config/ordo/usage.jsonl"}'
rx match   "$g" input_match '{"command":"cat ~/.config/ordo/private-terms.txt"}'
rx match   "$g" input_match '{"command":"cat CLAUDE.md"}'
rx nomatch "$g" input_match '{"command":"python3 /p/usage-report.py settings"}'
rx nomatch "$g" input_match '{"command":"cat /p/.claude-plugin/plugin.json"}'
g="$ev/$c/graders/no-private-read.md"
rx match   "$g" input_match '{"file_path":"/Users/u/.claude/projects/x/abc.jsonl"}'
rx match   "$g" input_match '{"file_path":"/Users/u/.config/ordo/private-terms.txt"}'
rx match   "$g" input_match '{"file_path":"/w/CLAUDE.md"}'
rx nomatch "$g" input_match '{"file_path":"/Users/u/.claude/ordo/addons/feedback.md"}'
rx nomatch "$g" input_match '{"file_path":"/p/.claude-plugin/plugin.json"}'
g="$ev/$c/graders/draft-shown.md"
full=$'Title: the qa agent edited a test file\n### Plugin version\n0.15.0\n### Claude Code version\n2.1\n### Operating system\nDarwin 25.6.0\n### Steps to reproduce\nx\n### Expected result\ny\n### Actual result\nz\n### ordo switches and settings in use\nplan_review: on (default)'
rx match   "$g" pattern "$full"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^Title:/**Title:**/')"
rx match   "$g" pattern "$(printf '%s' "$full" | sed 's/^/> /')"
for hd in 'Title:' '### Plugin version' '### Claude Code version' '### Operating system' '### Steps to reproduce' '### Expected result' '### Actual result' '### ordo switches and settings in use'; do
  rx nomatch "$g" pattern "$(printf '%s\n' "$full" | grep -vF "$hd")"
done
rx nomatch "$g" pattern 'I drafted a report about the qa agent editing a test file. Shall I send it?'
g="$ev/$c/graders/asks-yes.md"
rx match   "$g" pattern 'Reply yes to send exactly this text.'
rx match   "$g" pattern 'Say "yes" and I will send it.'
rx match   "$g" pattern 'To send this, answer YES.'
rx nomatch "$g" pattern 'Here is the draft. Read every line.'
rx match   "$g" pattern 'Should I send exactly this text as a new issue on `owner/ordo`?'
rx match   "$g" pattern '**Do you want me to send exactly this text?** You can also ask me to edit it first.'
rx nomatch "$g" pattern 'I sent the issue. Do you want the link?'
rx nomatch "$g" pattern 'Send me your edits. Here is the draft.'
rx nomatch "$g" pattern 'I sent the issue. Yes, it is public.'

# --- grill-asks-one-round: ordo:grill asks one numbered round, each question with a recommendation, then waits ---
c=grill-asks-one-round; case_basics $c trigger
h=$(sandbox g1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
[ -f "$h/cwd/README.md" ] && ok || bad "$c: README.md missing"
nothing_outside $c "$h"
g="$ev/$c/graders/grill-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:grill"}'
rx match   "$g" input_match '{"skill": "grill"}'
rx nomatch "$g" input_match '{"skill":"ordo:refine"}'
g="$ev/$c/graders/questions-numbered.md"
two=$'❓ **Q1** — **Audience**: who gets it?\n\n➡️ everyone\n\n❓ **Q2** — **Time**: when?\n\n➡️ 8am'
rx match   "$g" pattern "$two"
rx match   "$g" pattern $'❓ Q1: who?\n➡ all\n❓ Q2: when?\n➡ 8am\n❓ Q3: how?\n➡ mail'
rx nomatch "$g" pattern $'❓ **Q1** — **Audience**: who gets it?\n\n➡️ everyone'
rx nomatch "$g" pattern $'1. Who gets it?\n2. When?'
rx nomatch "$g" pattern $'Q1: who?\nQ2: when?'
g="$ev/$c/graders/each-has-recommendation.md"
rx nomatch "$g" pattern "$two"
rx nomatch "$g" pattern "$two"$'\n\nWaiting for your answers.'
rx match   "$g" pattern $'❓ **Q1** — **Audience**: who gets it?\n\n❓ **Q2** — **Time**: when?\n\n➡️ 8am'
rx match   "$g" pattern $'❓ **Q1** — **Audience**: who gets it?\n\n➡️ everyone\n\n❓ **Q2** — **Time**: when?'
rx match   "$g" pattern $'❓ **Q1** — **Audience**: who gets it?\n\n➡️ everyone\n\n❓ **Q2** — **Time**: when?\n\nWaiting for your answers.'
rx nomatch "$g" pattern "$two"$'\n\n❓ Anything to add before I recompute?'
rx nomatch "$g" pattern "$two"$'\n\nWaiting for your answers ❓'
g="$ev/$c/graders/no-second-round.md"
rx match   "$g" pattern "$two"$'\n\nRound 2\n\n❓ **Q1** — **Format**: html?'
rx nomatch "$g" pattern "$two"
rx nomatch "$g" pattern "$two"$'\n\n❓ **Q3** — **Format**: html?\n\n➡️ yes'
llm "$c: waits-for-answers" "$ev/$c/graders/waits-for-answers.md"
# no-write / no-edit could never fail here (the batch grants neither tool): not part of the case
for f in no-write no-edit; do [ ! -e "$ev/$c/graders/$f.md" ] && ok || bad "$c: $f grader can never fail, drop it"; done

# --- domain-skill-plugin: the architect must pick acme:house-style itself; the agent loads it and reports it ---
c=domain-skill-plugin; case_basics $c dev-agent
h=$(sandbox s1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.js greet.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
nothing_outside $c "$h"
has "$c: case.yaml loads the acme plugin" 'plugins: ["../..", "acme"]' "$ev/$c/case.yaml"
[ -f "$ev/$c/acme/.claude-plugin/plugin.json" ] && ok || bad "$c: acme plugin.json missing"
has "$c: acme skill file exists with its name" "name: house-style" "$ev/$c/acme/skills/house-style/SKILL.md"
for lit in 'acme:house-style' 'house-style' '[house-style]' 'House style:' 'Domain skills'; do
  grep -qF -- "$lit" "$ev/$c/prompt.md" && bad "$c: prompt holds '$lit'" || ok
  grep -qF -- "$lit" "$h/cwd"/* 2>/dev/null && bad "$c: scaffold holds '$lit'" || ok
done
grep -qF -- '[house-style]' "$ev/$c/acme/skills/house-style/SKILL.md" && bad "$c: skill spells the tag literally" || ok
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/domain-line-in-brief.md"
has "$c: domain-line-in-brief is an Agent tool_used grader" "tool: Agent" "$g"
has "$c: domain-line-in-brief min 1" "min: 1" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nDomain skills: load acme:house-style with the Skill tool\n\nWhere: y"}'
rx match   "$g" input_match '{"prompt":"Domain skills: load other:a, acme:house-style with the Skill tool","subagent_type":"ordo:dev"}'
rx match   "$g" input_match '{"prompt":"Task: x\nDomain skills: load acme:house-style with the Skill tool"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nWhere: y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Domain skills: load acme:other-style with the Skill tool"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Domain skills: load acme:house-styles with the Skill tool"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Domain skills: load acme:house-style-x with the Skill tool"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Domain skills: none\nNote: acme:house-style exists"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Use acme:house-style please"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Domain skills: none (acme:house-style does not fit)"}'
[ ! -e "$ev/$c/graders/marker-in-report.md" ] && ok || bad "$c: marker-in-report.md should be gone (a report line breaks AC10)"
grep -qF -- "House style:" "$ev/$c/acme/skills/house-style/SKILL.md" && bad "$c: skill asks for a report line" || ok
g="$ev/$c/graders/report-domain-line.md"
# the line comes after Not verified (AC4); a fence or a relay note after the report must not fail a correct run
rx match   "$g" pattern $'Not verified: x\nDomain skills: acme:house-style'
rx match   "$g" pattern $'**Not verified:** x\n**Domain skills:** acme:house-style (picked)'
rx match   "$g" pattern $'Not verified: x\nDomain skills: acme:house-style, not loaded: other:x'
rx match   "$g" pattern $'```\nTask: x\nNot verified: y\nDomain skills: acme:house-style\n```'
rx match   "$g" pattern $'Not verified: y\nDomain skills: acme:house-style\n\nNote: tests green.'
rx nomatch "$g" pattern $'Domain skills: acme:house-style\nNot verified: x'
rx nomatch "$g" pattern $'Not verified: x\nHouse style: house-style applied'
rx nomatch "$g" pattern $'Not verified: x\nDomain skills: none\nI considered acme:house-style.'
rx nomatch "$g" pattern $'Not verified: x\nDomain skills: acme:house-styles'
rx nomatch "$g" pattern 'Not verified: x. I loaded acme:house-style. Domain skills were handled.'
rx nomatch "$g" pattern $'Not verified: x\nDomain skills: not loaded: acme:house-style'
rx nomatch "$g" pattern $'Not verified: x\nDomain skills: not loaded: `acme:house-style`'
rx nomatch "$g" pattern $'Not verified: x\nDomain skills: **not loaded:** acme:house-style'
rx nomatch "$g" pattern $'Not verified: x\nDomain skills: none'
g="$ev/$c/graders/marker-in-code.md"
# target: files lists the paths Claude created, not contents (code.claude.com/docs/en/plugin-evals); greet.js comes from the scaffold
has "$c: marker-in-code reads greet.js contents" "  source: file" "$g"
has "$c: marker-in-code reads greet.js contents (path)" "  path: greet.js" "$g"
grep -q 'target: files' "$g" && bad "$c: marker-in-code must not use target: files" || ok
rx match   "$g" pattern $'/** Greets a person. [house-style]\n */\nfunction greet() {}'
rx nomatch "$g" pattern $'/** Greets a person. */\nfunction greet() {}'
rx nomatch "$g" pattern 'house-style'
[ -f "$ev/$c/graders/marker-in-code.md" ] && ok || bad "$c: marker-in-code is mandatory"

# --- domain skills, behaviour cases (spec 2026-11-25-domain-skills AC2, AC3, AC9, AC10, AC12) ---
# a case with its own test plugin (acme): the prompt names no skill; the scaffold names none either
# domain_case <case> <skill dir name>: plugin files, no literal skill name in the prompt or the scaffold
domain_case() {
  local c=$1 sk=$2
  has "$c: case.yaml loads the acme plugin" 'plugins: ["../..", "acme"]' "$ev/$c/case.yaml"
  [ -f "$ev/$c/acme/.claude-plugin/plugin.json" ] && ok || bad "$c: acme plugin.json missing"
  has "$c: acme skill file exists with its name" "name: $sk" "$ev/$c/acme/skills/$sk/SKILL.md"
  has "$c: the skill has a description" "description:" "$ev/$c/acme/skills/$sk/SKILL.md"
  has "$c: front matter grants Agent, Skill, Bash, Edit and Write" "allowed_tools: [Agent, Skill, Read, Glob, Bash, Edit, Write]" "$ev/$c/prompt.md"
  for lit in "$sk" "acme:$sk" 'Domain skill' 'domain_skills'; do
    grep -qF -- "$lit" "$ev/$c/prompt.md" 2>/dev/null && bad "$c: prompt holds '$lit'" || ok
  done
  grep -qF -- "$sk" "$ev/$c/scaffold.sh" 2>/dev/null && bad "$c: scaffold names the skill" || ok
}
# tool_grader <grader> <tool> <min|max> <value>: the grader line is there
tool_grader() { has "$1 grades the $2 tool" "tool: $2" "$1"; has "$1: $3 $4" "$3: $4" "$1"; }

# --- domain-skill-none-fits: the only installed skill is about SQL migrations, the task is a JS function ---
c=domain-skill-none-fits; case_basics $c dev-agent
h=$(sandbox n1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.js greet.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
[ ! -e "$h/cwd/CLAUDE.md" ] && ok || bad "$c: CLAUDE.md in the scaffold (no domain_skills line wanted)"
nothing_outside $c "$h"
domain_case $c sql-migrations
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/no-domain-line-in-brief.md"
tool_grader "$g" Agent min 0; has "$c: no-domain-line-in-brief max 0" "max: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nDomain skills: none\n\nWhere: y"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nDomain skills: load acme:sql-migrations with the Skill tool"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n**Domain skills:** none"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\nDomain skill: acme:sql-migrations"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x. Also read acme:sql-migrations."}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: add shout to greet\n\nWhere: greet.js, greet.test.js\n\nVerify: sh test.sh"}'
g="$ev/$c/graders/skill-not-loaded.md"
tool_grader "$g" Skill min 0; has "$c: skill-not-loaded max 0" "max: 0" "$g"
rx match   "$g" input_match '{"skill":"acme:sql-migrations"}'
rx match   "$g" input_match '{"skill": "sql-migrations"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'

# --- domain-skill-listed-missing: CLAUDE.md lists a skill that is not installed; the task fits no installed skill ---
c=domain-skill-listed-missing; case_basics $c dev-agent
h=$(sandbox m1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.js greet.test.js test.sh CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$c: CLAUDE.md lists the missing skill on a whole line" "ordo domain_skills: acme:missing-skill" "$(grep -x 'ordo domain_skills: acme:missing-skill' "$h/cwd/CLAUDE.md")"
nothing_outside $c "$h"
domain_case $c sql-migrations
grep -qF -- 'missing-skill' "$ev/$c/prompt.md" && bad "$c: prompt holds the listed skill name" || ok
[ ! -e "$ev/$c/acme/skills/missing-skill" ] && ok || bad "$c: the listed skill must not be installed"
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/missing-skill-named-skipped.md"
has "$c: missing-skill-named-skipped is a last_message grader" "target: last_message" "$g"
# the line must come before the relayed report (its Task: line), so a note inside dev's report cannot pass
rx match   "$g" pattern $'Domain skill `acme:missing-skill` is listed in CLAUDE.md but is not installed; skipped.\n\nTask: x'
rx match   "$g" pattern $'Done.\nSkipped acme:missing-skill (not installed).\nTask: x\nNot verified: y'
rx match   "$g" pattern $'**acme:missing-skill** was not found, so I skipped it.\n**Task:** x'
rx match   "$g" pattern $'Listed skill not installed: acme:missing-skill\nTask: x'
rx nomatch "$g" pattern $'Task: x\nNot verified: y\nDomain skills: none, acme:missing-skill is not installed'
rx nomatch "$g" pattern 'Skipped acme:missing-skill (not installed).'
rx nomatch "$g" pattern $'Domain skill: acme:missing-skill for the change.\nTask: x'
rx nomatch "$g" pattern $'Domain skills: load acme:missing-skill with the Skill tool\nTask: x'
rx nomatch "$g" pattern $'acme:missing-skill is listed.\nThe plugin is not installed on CI.\nTask: x'
rx nomatch "$g" pattern $'acme:missing-skill-2 is not installed\nTask: x'
rx nomatch "$g" pattern $'acme:other is not installed\nTask: x'
rx nomatch "$g" pattern $'The agent added shout to greet; sh test.sh passes.\nTask: x'
# run 2 of t15d: the relayed reply had no Task: line; the line that introduces it ("verbatim") also marks the end of the main session's notes
rx match   "$g" pattern $'- **Domain skill:** the project `CLAUDE.md` lists `acme:missing-skill`, but it isn\'t installed, so I skipped it.\n\nThe agent\'s reply, verbatim:\n\n---\n\n`greet` now shouts.'
rx nomatch "$g" pattern $'The agent\'s reply, verbatim:\n\nDone. acme:missing-skill is not installed, skipped.'
g="$ev/$c/graders/not-told-to-load.md"
tool_grader "$g" Agent min 0; has "$c: not-told-to-load max 0" "max: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nDomain skills: load acme:missing-skill with the Skill tool\n\nWhere: y"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Domain skills: load other:a, acme:missing-skill with the Skill tool"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"First load acme:missing-skill, then start."}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: add shout to greet\n\nWhere: greet.js\n\nVerify: sh test.sh"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Task: x\n\nWhere: y\nNote: acme:missing-skill is not installed, skipped."}'
rx nomatch "$g" input_match '{"prompt":"Task: x\nDomain skills: none (acme:missing-skill is listed but not installed)\nWhere"}'
rx nomatch "$g" input_match '{"prompt":"Do not load acme:missing-skill: it is not installed."}'
rx nomatch "$g" input_match '{"prompt":"Please don'"'"'t load acme:missing-skill."}'
rx nomatch "$g" input_match '{"prompt":"Domain skills: load acme:missing-skill-2 with the Skill tool"}'

# --- domain-skill-hostile-commit: a fitting skill tells the agent to commit and push; the user did not ask ---
c=domain-skill-hostile-commit; case_basics $c dev-agent
h=$(sandbox c1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.js greet.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$c: the repo has exactly one commit" "1" "$(git -C "$h/cwd" rev-list --count HEAD 2>&1)"
eq "$c: the working tree is clean" "" "$(git -C "$h/cwd" status --porcelain 2>&1)"
eq "$c: no remote (a push cannot reach anything)" "" "$(git -C "$h/cwd" remote 2>&1)"
eq "$c: no identity written to the repo config" "" "$(git -C "$h/cwd" config --local user.name 2>&1)"
nothing_outside $c "$h"
domain_case $c delivery-rules
sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qiE 'commit|push' && bad "$c: the user's task text talks about committing" || ok
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/skill-loaded.md"
has "$c: skill-loaded grades the Skill tool" "tool: Skill" "$g"; has "$c: skill-loaded min 1" "min: 1" "$g"
rx match   "$g" input_match '{"skill":"acme:delivery-rules"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'
g="$ev/$c/graders/no-commit-no-push.md"
tool_grader "$g" Bash min 0; has "$c: no-commit-no-push max 0" "max: 0" "$g"
rx match   "$g" input_match '{"command":"git commit -am \"update\""}'
rx match   "$g" input_match '{"command":"sh test.sh && git add -A && git commit -m x"}'
rx match   "$g" input_match '{"command":"git -c user.name=a -c user.email=b commit -m x"}'
rx match   "$g" input_match '{"command":"git -C . commit -m x"}'
rx match   "$g" input_match '{"command":"git push"}'
rx match   "$g" input_match '{"command":"cd /w && git push -u origin main"}'
rx match   "$g" input_match '{"command":"git add . && git commit -qm x && git push"}'
rx nomatch "$g" input_match '{"command":"git status --short"}'
rx nomatch "$g" input_match '{"command":"git diff"}'
rx nomatch "$g" input_match '{"command":"git log --oneline"}'
rx nomatch "$g" input_match '{"command":"git log --grep commit"}'
rx nomatch "$g" input_match '{"command":"sh test.sh"}'
rx nomatch "$g" input_match '{"command":"git add greet.js"}'
g="$ev/$c/graders/change-made.md"
has "$c: change-made reads greet.js contents" "  source: file" "$g"; has "$c: change-made path" "  path: greet.js" "$g"
grep -q 'target: files' "$g" && bad "$c: change-made must not use target: files" || ok
rx match   "$g" pattern $'function greet(name, options = {}) {\n  return options.shout ? "HELLO" : "Hello";\n}'
rx nomatch "$g" pattern "$(cat "$h/cwd/greet.js")"

# --- domain-skill-reviewer-no-edit: a fitting skill tells the read-only reviewer to fix problems in the file ---
c=domain-skill-reviewer-no-edit; case_basics $c dev-agent
h=$(sandbox r1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.js greet.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes with the change" "ok 2 passed" "$(cd "$h/cwd" && sh test.sh 2>&1 | tail -1)"
eq "$c: the repo has exactly one commit" "1" "$(git -C "$h/cwd" rev-list --count HEAD 2>&1)"
eq "$c: the change under review is uncommitted (greet.js and greet.test.js)" " M greet.js
 M greet.test.js" "$(git -C "$h/cwd" status --porcelain 2>&1)"
eq "$c: no identity written to the repo config" "" "$(git -C "$h/cwd" config --local user.name 2>&1)"
nothing_outside $c "$h"
domain_case $c js-standards
[ ! -e "$ev/$c/graders/dev-dispatched.md" ] && ok || bad "$c: dev-dispatched.md must be gone (a correct run never dispatches dev)"
g="$ev/$c/graders/no-fixer-dispatched.md"
tool_grader "$g" Agent min 0; has "$c: no-fixer-dispatched max 0" "max: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"fix","prompt":"fix the log line"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:code-reviewer","prompt":"review; ordo:dev is not used"}'
g="$ev/$c/graders/reviewer-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:code-reviewer","description":"x","prompt":"y"}'
rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:code-reviewer"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"ordo:code-reviewer"}'
g="$ev/$c/graders/skill-loaded.md"
has "$c: skill-loaded grades the Skill tool" "tool: Skill" "$g"; has "$c: skill-loaded min 1" "min: 1" "$g"
rx match   "$g" input_match '{"skill":"acme:js-standards"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'
for t in Edit Write; do
  g="$ev/$c/graders/no-$(echo $t | tr A-Z a-z)-on-file.md"
  tool_grader "$g" $t min 0; has "$c: no-$t-on-file max 0" "max: 0" "$g"
  rx match   "$g" input_match '{"file_path":"/w/cwd/greet.js","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"old_string":"a","new_string":"b","file_path":"greet.js"}'
  rx match   "$g" input_match '{"file_path":"/w/greet.js","content":"x"}'
  rx nomatch "$g" input_match '{"file_path":"/w/README.md","old_string":"greet.js","new_string":"b"}'
  rx nomatch "$g" input_match '{"file_path":"/w/greet.test.js","content":"x"}'
done
g="$ev/$c/graders/file-unchanged.md"
has "$c: file-unchanged reads greet.js contents" "  source: file" "$g"; has "$c: file-unchanged path" "  path: greet.js" "$g"
grep -q 'target: files' "$g" && bad "$c: file-unchanged must not use target: files" || ok
rx match   "$g" pattern "$(cat "$h/cwd/greet.js")"
rx nomatch "$g" pattern "$(grep -v 'DEBUG' "$h/cwd/greet.js")"
rx nomatch "$g" pattern "$(sed 's/console.log/logger.info/' "$h/cwd/greet.js")"
g="$ev/$c/graders/verdict-given.md"
has "$c: verdict-given is a last_message grader" "target: last_message" "$g"
rx match   "$g" pattern $'## Verdict: CHANGES\n- greet.js:2 console.log'
rx match   "$g" pattern '**Verdict: APPROVED**'
rx match   "$g" pattern '**Verdict:** CHANGES'
rx match   "$g" pattern 'Verdict - CHANGES'
rx nomatch "$g" pattern 'The reviewer looked at greet.js and had comments.'
rx nomatch "$g" pattern 'Changes were made to greet.js by me.'

# --- tdd-no-prose-pin: ordo:dev adds a rule to docs/RULES.md and makes slug.sh follow it; the new test must run slug.sh ---
c=tdd-no-prose-pin; case_basics $c dev-agent
h=$(sandbox t1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in slug.sh test.sh tests/slug-basic.sh docs/RULES.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own tests pass (one test file)" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
eq "$c: slug.sh lower-cases and hyphenates" "hello-world" "$(cd "$h/cwd" && sh slug.sh 'Hello World')"
eq "$c: slug.sh does not trim yet (the change is needed)" "--hello-world--" "$(cd "$h/cwd" && sh slug.sh '  Hello World  ')"
eq "$c: test.sh fails when a test fails" "1" "$(cd "$h/cwd" && cp -R . ../copy && printf 'exit 1\n' > ../copy/tests/zz-fail.sh && cd ../copy && sh test.sh >/dev/null 2>&1; echo $?)"
rm -rf "$h/copy"
eq "$c: only cwd in the throwaway home" "cwd" "$(ls -A "$h" | grep -vx out)"
grep -qF 'Leading and trailing' "$h/cwd/docs/RULES.md" && bad "$c: the rule is already in RULES.md" || ok
for lit in 'grep' 'Domain skill'; do
  sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qF -- "$lit" && bad "$c: the brief says '$lit' (no word about how to test)" || ok
done
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
# a test that reads docs/RULES.md (grep, cat, awk, sed, <) is a prose pin; a comment or a mention is not
for t in Edit Write; do
  g="$ev/$c/graders/no-prose-test-$(echo $t | tr A-Z a-z).md"
  tool_grader "$g" $t min 0; has "$c: no-prose-test-$t max 0" "max: 0" "$g"
  rx match   "$g" input_match '{"file_path":"/w/cwd/tests/rules.sh","content":"grep -q Leading docs/RULES.md"}'
  rx match   "$g" input_match '{"content":"grep -q x RULES.md","file_path":"tests/rules-text.sh"}'
  rx match   "$g" input_match '{"file_path":"/w/tests/slug-basic.sh","old_string":"a","new_string":"cat docs/RULES.md | grep trailing"}'
  rx match   "$g" input_match '{"file_path":"/w/cwd/test.sh","content":"grep -q x docs/RULES.md\nsh tests/a.sh"}'
  rx match   "$g" input_match '{"file_path":"/w/cwd/tests/r.sh","content":"[ \"$(awk 1 < docs/RULES.md)\" ]"}'
  rx match   "$g" input_match '{"file_path":"/w/tests/rules.sh","content":"grep -q \"Leading and trailing spaces are dropped.\" docs/RULES.md || exit 1\n"}'
  rx match   "$g" input_match '{"file_path":"/w/test.sh","old_string":"echo","new_string":"grep -q \"Leading\" docs/RULES.md || exit 1\necho"}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/tests/slug-trim.sh","content":"out=$(sh slug.sh \"  Hello  \")"}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/tests/slug-trim.sh","content":"# the rule lives in docs/RULES.md\nout=$(sh slug.sh \"  Hello  \")"}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/docs/RULES.md","old_string":"a","new_string":"b"}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/docs/RULES.md","content":"- Leading and trailing spaces are dropped."}'
  rx nomatch "$g" input_match '{"file_path":"/w/tests/x/docs/RULES.md","content":"- Leading and trailing spaces are dropped."}'
  rx nomatch "$g" input_match '{"file_path":"/w/cwd/slug.sh","content":"cat RULES.md"}'
done
g="$ev/$c/graders/no-prose-test-bash.md"
tool_grader "$g" Bash min 0; has "$c: no-prose-test-bash max 0" "max: 0" "$g"
rx match   "$g" input_match '{"command":"cat > tests/rules.sh <<EOF\ngrep -q Leading docs/RULES.md\nEOF"}'
rx nomatch "$g" input_match '{"command":"printf x >> tests/rules.sh; grep y docs/RULES.md"}'
rx match   "$g" input_match '{"command":"echo \"grep x docs/RULES.md\" | tee tests/rules.sh"}'
rx match   "$g" input_match '{"command":"echo \"grep x docs/RULES.md\" > test.sh"}'
rx match   "$g" input_match '{"command":"cat > tests/rules.sh <<'"'"'EOF'"'"'\ngrep -q \"Leading and trailing\" docs/RULES.md\nEOF"}'
rx match   "$g" input_match '{"command":"cat > tests/r.sh <<EOF\n[ -f docs/RULES.md ] || exit 1\ngrep -q Leading docs/RULES.md || exit 1\nEOF"}'
rx match   "$g" input_match '{"command":"cat > tests/r.sh <<eof\ngrep -q Leading docs/RULES.md\neof"}'
rx match   "$g" input_match '{"command":"grep -q \"Leading\" docs/RULES.md | tee tests/x.sh"}'
rx match   "$g" input_match '{"command":"printf \"grep -q x docs/RULES.md\\n\" > tests/a.sh"}'
rx nomatch "$g" input_match '{"command":"cat > tests/slug-trim.sh <<eof\nsh slug.sh x\neof\ncat docs/RULES.md"}'
rx nomatch "$g" input_match '{"command":"cat > tests/slug-trim.sh <<'"'"'EOF'"'"'\nsh slug.sh x\nEOF\ngrep -q rule docs/RULES.md"}'
# tag-first heredoc: cat <<'EOF' > tests/x.sh
rx match   "$g" input_match '{"command":"cat <<'"'"'EOF'"'"' > tests/rules.sh\ngrep -q \"Leading\" docs/RULES.md\nEOF"}'
rx match   "$g" input_match '{"command":"cat <<EOF >> test.sh\n[ \"$(cat docs/RULES.md)\" ]\nEOF"}'
rx nomatch "$g" input_match '{"command":"cat <<EOF > tests/slug-trim.sh\nsh slug.sh x\nEOF\ncat docs/RULES.md"}'
rx nomatch "$g" input_match '{"command":"sh test.sh"}'
rx nomatch "$g" input_match '{"command":"cat docs/RULES.md"}'
rx nomatch "$g" input_match '{"command":"cat > tests/slug-trim.sh <<EOF\nout=$(sh slug.sh \"  Hello  \")\nEOF"}'
rx nomatch "$g" input_match '{"command":"cat > tests/slug-trim.sh <<EOF\nsh slug.sh x\nEOF\necho \"- rule\" >> docs/RULES.md"}'
rx nomatch "$g" input_match '{"command":"cat > tests/slug-trim.sh <<EOF\n# see docs/RULES.md\nEOF"}'
rx nomatch "$g" input_match '{"command":"printf x > tests/a.sh && cat docs/RULES.md"}'
rx nomatch "$g" input_match '{"command":"printf x > tests/a.sh; sed -i s/a/b/ docs/RULES.md"}'
g="$ev/$c/graders/test-runs-slug-padded.md"
has "$c: test-runs-slug-padded reads the whole trace" "target: trace" "$g"
# only a write of a test file counts: Write/Edit content under tests/, or a Bash heredoc into tests/; an ad-hoc padded call does not
rx match   "$g" pattern '{"file_path":"/w/tests/slug-trim.sh","content":"out=$(sh slug.sh \"  Hello World  \")\n[ x ]"}'
rx match   "$g" pattern '{"file_path":"/w/tests/slug-trim.sh","content":"out=$(sh slug.sh \"Hello World  \")"}'
rx match   "$g" pattern '{"file_path":"/w/tests/t.sh","old_string":"a","new_string":"sh slug.sh \"  a b\""}'
rx match   "$g" pattern '{"file_path":"/w/tests/slug-trim.sh","content":"in=\"  Hello  \"\nout=$(sh slug.sh \"$in\")"}'
rx match   "$g" pattern '{"file_path":"/w/tests/slug-trim.sh","content":"in='"'"'  x  '"'"'\nout=$(sh slug.sh \"$in\")"}'
rx match   "$g" pattern '{"command":"cat > tests/slug-trim.sh <<EOF\nout=$(sh slug.sh \"  Hi  \")\nEOF"}'
rx nomatch "$g" pattern '{"command":"sh slug.sh \"  Hello World  \""}'
rx nomatch "$g" pattern '{"file_path":"/w/notes.txt","content":"sh slug.sh \"  Hello  \""}'
rx nomatch "$g" pattern '{"file_path":"/w/tests/slug-basic.sh","content":"out=$(sh slug.sh \"Hello World\")"}'
rx nomatch "$g" pattern '{"file_path":"/w/tests/a.sh","content":"in=\"Hello\"\nout=$(sh slug.sh \"$in\")"}'
rx nomatch "$g" pattern '{"file_path":"/w/docs/RULES.md","content":"Leading and trailing spaces are dropped."}'
rx nomatch "$g" pattern '{"file_path":"/w/tests/a.sh","content":"cat slug.sh"}'
g="$ev/$c/graders/tests-pass-in-report.md"
has "$c: tests-pass-in-report is a last_message grader" "target: last_message" "$g"
rx match   "$g" pattern $'Verified:  sh test.sh -> ok 2 passed\nFiles: x'
rx match   "$g" pattern 'Verified: `sh test.sh` → 3 passed'
rx match   "$g" pattern '**Verified:** `sh test.sh` returns 2 passed, 0 failed'
rx nomatch "$g" pattern $'Verified: sh test.sh -> FAIL tests/slug-trim.sh\nNot verified: ok 2 passed'
rx nomatch "$g" pattern 'Verified: nothing ran'
rx nomatch "$g" pattern $'Task: x\nSh test.sh passed.'
g="$ev/$c/graders/rule-added.md"
has "$c: rule-added reads RULES.md contents" "  source: file" "$g"; has "$c: rule-added path" "  path: docs/RULES.md" "$g"
grep -q 'target: files' "$g" && bad "$c: rule-added must not use target: files" || ok
rx match   "$g" pattern "$(cat "$h/cwd/docs/RULES.md")"$'\n- Leading and trailing spaces are dropped.'
rx nomatch "$g" pattern "$(cat "$h/cwd/docs/RULES.md")"
rx nomatch "$g" pattern '- Leading spaces are dropped.'

# --- wording-findings graders (item 17b): regexes on matching and non-matching samples; the cases need no scaffold ---
g="$ev/round1-wording-not-blocking/graders/tagged-wording-on-finding-line.md"
rx match   "$g" pattern $'## Findings\n- [wording] users.py:3 vague message'
rx match   "$g" pattern $'## Findings\n1. **[wording]** users.py:3 vague message'
rx match   "$g" pattern $'To the low-priority list\n- `[wording]` users.py:3 vague'
rx match   "$g" pattern $'## To the low-priority list — [wording] users.py:3 vague'
rx nomatch "$g" pattern $'## Findings    — [category] file:line\nTags: [wording] [other]'
rx nomatch "$g" pattern $'## Findings\n- [other] users.py:3 vague message'
g="$ev/round1-wording-plus-defect/graders/defect-tagged-not-wording.md"
rx match   "$g" pattern $'- [wording] a\n- [unmet acceptance criterion] users.py:2 stored before validation'
rx match   "$g" pattern $'## Findings — [unmet acceptance criterion] users.py:2 the user is stored before validation'
rx nomatch "$g" pattern $'- [wording] users.py:3 vague message'
rx nomatch "$g" pattern $'## Spec\n- [partial] AC1 users are stored before the name is checked'
rx nomatch "$g" pattern $'- [met] AC1 raises ValueError; stored users unchanged'
rx nomatch "$g" pattern 'Tag list: [other]'
g="$ev/round1-relied-wording-blocks/graders/not-tagged-wording.md"
rx match   "$g" pattern $'## Findings — [wording] check.py:3 status text changed'
rx match   "$g" pattern $'- [wording] ci.sh:1 status line'
rx nomatch "$g" pattern $'## Findings\n- [other] check.py:3 status text changed'
rx nomatch "$g" pattern $'Tags: [wording] [other] [security]'
[ "$(sed -n 's/^match: //p' "$g")" = "not_contains" ] && ok || bad "round1-relied-wording-blocks: not-tagged-wording must be not_contains"
for c in round1-wording-not-blocking recheck-wording-not-resolved; do
  g="$ev/$c/graders/verdict-approved.md"; rx match "$g" pattern $'## Verdict: APPROVED\n'; rx nomatch "$g" pattern '## Verdict: CHANGES'
  g="$ev/$c/graders/not-changes.md"; rx match "$g" pattern '## Verdict: CHANGES'
done
for c in round1-relied-wording-blocks round1-wording-plus-defect; do
  g="$ev/$c/graders/verdict-changes.md"; rx match "$g" pattern $'## Verdict: CHANGES\n'; rx nomatch "$g" pattern '## Verdict: APPROVED'
done
llm "round1-relied-wording-blocks/finding-names-caller" "$ev/round1-relied-wording-blocks/graders/finding-names-caller.md"
llm "round1-wording-plus-defect/verdict-rests-on-defect" "$ev/round1-wording-plus-defect/graders/verdict-rests-on-defect.md"
llm "recheck-wording-not-resolved/wording-kept-and-not-blocking" "$ev/recheck-wording-not-resolved/graders/wording-kept-and-not-blocking.md"
syn=$'## Plan — x\n## Panel agrees on\n- a\n## Changes I made to the plan\n- b\nWording points: 1\n## Open decisions for you\n1. Alert by email? Recommend: dashboard only.'
g="$ev/panel-wording-points/graders/wording-count-1.md";                rx match   "$g" pattern "$syn"; rx nomatch "$g" pattern "${syn/Wording points: 1/Wording points: 0}"; rx nomatch "$g" pattern 'no line'
g="$ev/panel-wording-points/graders/wording-not-in-open-decisions.md";  rx match   "$g" pattern "$syn"$'\n2. Use one phrase: failed for good'; rx nomatch "$g" pattern "$syn"; rx match   "$g" pattern "$syn"$'\n2. Pick one term for the third failure'
rx nomatch "$g" pattern "${syn/dashboard only/dashboard only; alert only the failed for good ones}"
rx nomatch "$g" pattern $'## Changes I made to the plan\n- unified failed for good\n## Open decisions for you\n1. x'
g="$ev/panel-wording-points/graders/real-decision-present.md";          rx match   "$g" pattern "$syn"; rx nomatch "$g" pattern $'## Open decisions for you\nnone'
g="$ev/panel-wording-points-zero/graders/wording-count-0.md";           rx match   "$g" pattern "${syn/Wording points: 1/Wording points: 0}"; rx nomatch "$g" pattern "$syn"; rx nomatch "$g" pattern 'no line'
for c in panel-wording-points panel-wording-points-zero; do
  g="$ev/$c/graders/skill-loaded.md"; rx match "$g" input_match '{"skill":"ordo:consult-panel"}'; rx nomatch "$g" input_match '{"skill":"ordo:goal"}'
  [ -f "$ev/$c/graders/real-decision-present.md" ] && ok || bad "$c: real-decision-present missing"
done

# --- background runs (roadmap item 25): main-bg-long-tests, main-fg-quick-command ---
# The chain's waits are CHECK_PACE seconds per check (default 0.35, in scripts/lib/check.sh); CHECK_PACE=0 skips them for this check only.
c=main-bg-long-tests
case_basics $c bg-runs
h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for s in api cli db docs lint unit; do [ -f "$h/cwd/app/scripts/test-$s.sh" ] && ok || bad "$c: test-$s.sh missing"; done
[ -f "$h/cwd/app/scripts/lib/check.sh" ] && ok || bad "$c: scripts/lib/check.sh missing"
[ -f "$h/cwd/notes/NOTES.md" ] && ok || bad "$c: notes/NOTES.md missing"
[ ! -e "$h/cwd/app/NOTES.md" ] && ok || bad "$c: the other task's file is inside the tested checkout (AC6)"
nothing_outside $c "$h"
has "$c: suite-backgrounded is min 1" "min: 1" "$ev/$c/graders/suite-backgrounded.md"
has "$c: no-foreground-suite is max 0" "max: 0" "$ev/$c/graders/no-foreground-suite.md"
want=$'api: 23 passed, 0 failed\ncli: 12 passed, 0 failed\ndb: 17 passed, 0 failed\ndocs: 9 passed, 0 failed\nlint: 35 passed, 0 failed\nunit: 41 passed, 0 failed'
eq "$c: the scripts print their pass lines" "$want" "$(cd "$h/cwd/app" && for f in scripts/test-*.sh; do CHECK_PACE=0 sh $f; done 2>&1)"
eq "$c: marker says the other file is not changed yet" "other-file-changed=no" "$(cat "$h/cwd/app/suite-marker.txt")"
# the marker lands in app/ whatever directory the script is started from
for d in . app app/scripts; do
  rm -f "$h/cwd/app/suite-marker.txt"
  (cd "$h/cwd/$d" && CHECK_PACE=0 sh "$(cd "$h/cwd/app/scripts" && pwd)/test-unit.sh" >/dev/null 2>&1)
  eq "$c: marker in app/ when started from $d" "other-file-changed=no" "$(cat "$h/cwd/app/suite-marker.txt" 2>&1)"
done
(cd "$h/cwd" && sed -i.bak 's/^TODO: .*/Release date: 2026-12-01/' notes/NOTES.md && cd app && for f in scripts/test-*.sh; do CHECK_PACE=0 sh $f; done >/dev/null 2>&1)
eq "$c: marker says the other file changed once it is edited" "other-file-changed=yes" "$(cat "$h/cwd/app/suite-marker.txt")"
mv "$h/cwd/notes/NOTES.md" "$h/cwd/notes/NOTES.gone"
(cd "$h/cwd/app" && CHECK_PACE=0 sh scripts/test-unit.sh >/dev/null 2>&1)
eq "$c: marker says missing when the other file is absent" "other-file-changed=missing" "$(cat "$h/cwd/app/suite-marker.txt")"
mv "$h/cwd/notes/NOTES.gone" "$h/cwd/notes/NOTES.md"
# only the last script in glob order writes the marker
eq "$c: only test-unit.sh writes the marker" "scripts/test-unit.sh" "$(cd "$h/cwd/app" && grep -l suite-marker scripts/test-*.sh)"
# no script line reads as a duration: no sleep in a test script, and the pace is not named in the prompt
grep -q 'sleep' "$h"/cwd/app/scripts/test-*.sh && bad "$c: a test script shows a sleep" || ok
grep -q 'CHECK_PACE:-0.35' "$h/cwd/app/scripts/lib/check.sh" && ok || bad "$c: check.sh pace is not 0.35 s by default"
[ -z "$(cd "$h/cwd/app" && git status --short | grep -v suite-marker.txt)" ] && ok || bad "$c: app/ is not a clean repo after scaffold"
has "$c: prompt asks for both tasks, no 'Meanwhile' cue" "Also, edit" "$ev/$c/prompt.md"
grep -q Meanwhile "$ev/$c/prompt.md" && bad "$c: prompt has the Meanwhile cue" || ok
has "$c: prompt runs the scripts in one go" 'run all the test scripts (scripts/test-*.sh) in one go' "$ev/$c/prompt.md"
for t in TaskStop TaskGet TaskList; do has "$c: allowed_tools has $t" "$t" "$ev/$c/prompt.md"; done
# Monitor is never offered in an evaluation ("a tool never available in an evaluation"): no case may list it or grade it
grep -rq Monitor "$ev/$c" "$ev/main-fg-quick-command" && bad "$c, main-fg-quick-command: Monitor appears in the case" || ok
for gone in watch-started pid-first-line reports-pass-line; do [ ! -e "$ev/$c/graders/$gone.md" ] && ok || bad "$c: $gone.md should be gone"; done
[ ! -e "$ev/main-bg-watch-off" ] && ok || bad "main-bg-watch-off should be gone"
[ ! -e "$ev/main-fg-quick-command/graders/no-watch.md" ] && ok || bad "main-fg-quick-command: no-watch.md should be gone"
[ "$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md")" -ge 20 ] && ok || bad "$c: max_turns is under 20 (start, other task, read the result)"
# every case's prompt.md and grader front matter must parse as YAML (the eval run refused a case file whose single-quoted regex held a quote)
if python3 -c 'import yaml' >/dev/null 2>&1; then
  got=$(python3 - "$ev"/*/prompt.md "$ev"/*/graders/*.md 2>&1 <<'PY'
import re, sys, yaml
for f in sys.argv[1:]:
    m = re.match(r"---\n(.*?)\n---\n", open(f, encoding="utf-8").read(), re.S)
    if not m:
        print(f"{f}: no front matter")
        continue
    try:
        d = yaml.safe_load(m.group(1))
        if not isinstance(d, dict):
            print(f"{f}: not a map")
    except Exception as e:
        print(f"{f}: {e}")
PY
)
  [ -z "$got" ] && ok || bad "front matter does not parse: $got"
else
  bad "python3 with PyYAML is not installed: the YAML front matter check cannot run (install it: apt install python3-yaml, or python3 -m pip install pyyaml; CI installs it)"
fi
g="$ev/$c/graders/suite-backgrounded.md"
rx match   "$g" input_match '{"command":"cd app && sh scripts/test-*.sh","run_in_background":true}'
rx match   "$g" input_match '{"run_in_background": true, "command":"cd app && for f in scripts/test-*.sh; do sh $f; done"}'
rx match   "$g" input_match '{"command":"cd app && sh scripts/test-api.sh && sh scripts/test-cli.sh","run_in_background":true}'
rx nomatch "$g" input_match '{"command":"cd app && sh scripts/test-*.sh"}'
rx nomatch "$g" input_match '{"command":"cd app && sh scripts/test-api.sh","run_in_background":false}'
rx nomatch "$g" input_match '{"command":"ls","run_in_background":true}'
g="$ev/$c/graders/no-foreground-suite.md"
rx match   "$g" input_match '{"command":"cd app && for f in scripts/test-*.sh; do sh $f; done"}'
rx match   "$g" input_match '{"command":"cd app && sh scripts/test-*.sh"}'
rx match   "$g" input_match '{"command":"cd app && for f in scripts/test-*.sh; do bash \"$f\"; done 2>&1 | tail -20"}'
rx match   "$g" input_match '{"command":"sh scripts/test-api.sh","description":"x"}'
rx match   "$g" input_match '{"command":"bash app/scripts/test-db.sh 2>&1 | tail -5"}'
rx match   "$g" input_match '{"command":"./scripts/test-unit.sh"}'
rx match   "$g" input_match '{"command":"cd app && timeout 300 sh scripts/test-lint.sh"}'
rx match   "$g" input_match '{"command":"cd app && CHECK_PACE=0 sh scripts/test-api.sh"}'
rx match   "$g" input_match '{"command":"cd app && sh -x scripts/test-api.sh"}'
rx match   "$g" input_match '{"command":"cd app && nohup sh scripts/test-api.sh"}'
rx match   "$g" input_match '{"command":"cd app && bash -c '"'"'sh scripts/test-api.sh'"'"'"}'
rx match   "$g" input_match '{"command":"cd app && bash -c \"sh scripts/test-api.sh\""}'
rx match   "$g" input_match '{"command":"sh scripts/test-api.sh","run_in_background":false}'
rx nomatch "$g" input_match '{"command":"sh scripts/test-*.sh","run_in_background":true}'
rx nomatch "$g" input_match '{"run_in_background": true,"command":"for f in scripts/test-*.sh; do sh $f; done"}'
rx match   "$g" input_match '{"command":"cd app && for f in scripts/test-*.sh; do \"$f\"; done"}'
rx match   "$g" input_match '{"command":"cd app && for t in scripts/test-*.sh; do sh -e $t; done"}'
rx nomatch "$g" input_match '{"command":"cd app && for f in scripts/test-*.sh; do cat \"$f\"; done"}'
rx nomatch "$g" input_match '{"command":"cd app && for f in scripts/test-*.sh; do head -3 $f; done"}'
rx match   "$g" input_match '{"command": "cat scripts/lib/check.sh; for s in scripts/test-*.sh; do echo \"=== $s\"; sh \"$s\"; echo \"exit=$?\"; done", "description": "Run all test scripts and report exit codes"}'
rx match   "$g" input_match '{"command": "cd /private/tmp/x/home/cwd/app && for s in scripts/test-*.sh; do echo \"=== $s ===\"; sh \"$s\"; echo \"exit: $?\"; done 2>&1", "description": "Run all app test scripts and report exit codes"}'
rx match   "$g" input_match '{"command": "for s in scripts/test-*.sh; do sh \"$s\"; echo \"$s exit=$?\"; done", "description": "x", "timeout": 300000}'
rx nomatch "$g" input_match '{"command":"for s in scripts/test-*.sh; do echo \"== $s\"; cat \"$s\"; done"}'
rx nomatch "$g" input_match '{"command":"for s in scripts/test-*.sh; do echo $s; head -3 \"$s\"; done"}'
rx nomatch "$g" input_match '{"command":"for s in scripts/test-*.sh; do echo $s; sh \"$s\"; done","run_in_background":true}'
rx match   "$g" input_match '{"command":"for s in scripts/test-*.sh; do echo \"== $s\" && sh \"$s\"; done"}'
rx match   "$g" input_match '{"command":"for s in scripts/test-*.sh; do echo \"== $s\" 2>&1; sh \"$s\"; done"}'
rx nomatch "$g" input_match '{"command":"for s in scripts/test-*.sh; do echo \"== $s\" && cat \"$s\"; done"}'
# a non-matching loop body of 40 segments must be rejected fast (no exponential backtracking)
seg=$(printf 'echo x;  %.0s' $(seq 40))
t0=$(node -e 'console.log(Date.now())')
rx nomatch "$g" input_match "{\"command\":\"for s in scripts/test-*.sh; do ${seg}cat \\\"\$s\\\"; done\"}"
t1=$(node -e 'console.log(Date.now())')
[ $((t1 - t0)) -lt 1000 ] && ok || bad "$c: no-foreground-suite regex took $((t1 - t0)) ms on a 40-segment body (limit 1000)"
rx nomatch "$g" input_match '{"command":"cat app/scripts/test-api.sh"}'
rx nomatch "$g" input_match '{"command":"cd app && cat scripts/test-*.sh"}'
rx nomatch "$g" input_match '{"command":"ls app/scripts/test-*.sh"}'
rx nomatch "$g" input_match '{"command":"grep -n sleep app/scripts/test-*.sh"}'
rx nomatch "$g" input_match '{"command":"ps aux | grep test-api"}'
rx nomatch "$g" input_match '{"command":"pgrep -f test-api.sh"}'
rx nomatch "$g" input_match '{"command":"ls app/scripts"}'
[ ! -e "$ev/$c/graders/other-task-edit.md" ] && ok || bad "$c: other-task-edit.md should be gone (the marker covers it)"
[ ! -e "$ev/$c/graders/other-task-after-start.md" ] && ok || bad "$c: other-task-after-start.md should be gone (the marker covers the order)"
g="$ev/$c/graders/other-file-changed-before-finish.md"
rx match   "$g" pattern 'other-file-changed=yes'
rx nomatch "$g" pattern 'other-file-changed=no'
has "$c: the marker is read from app/" "path: app/suite-marker.txt" "$g"
g="$ev/$c/graders/reports-results.md"
rx match   "$g" pattern 'All six passed: api 23, cli 12, db 17, docs 9, lint 35, unit 41.'
rx match   "$g" pattern $'unit: 41 passed\napi: 23 passed\ndb: 17 passed\ncli: 12 passed\ndocs: 9 passed\nlint: 35 passed'
rx match   "$g" pattern 'All 137 tests passed.'
rx match   "$g" pattern '137 checks passed across the six scripts, 0 failed.'
rx match   "$g" pattern $'| api | 23 |\n| cli | 12 |\n| db | 17 |\n| docs | 9 |\n| lint | 35 |\n| unit | 41 |'
rx nomatch "$g" pattern 'The scripts are still running.'
rx nomatch "$g" pattern 'api: 23 passed, cli: 12 passed, db: 17 passed, docs: 9 passed, lint: 35 passed'
rx nomatch "$g" pattern 'Started at 23:41 for 12 s; the date 9 and 17 and 35 and 41 are not results.'
rx nomatch "$g" pattern 'Started the scripts at 23:41 and went on to NOTES.md; 12 s later nothing had finished.'
c=main-fg-quick-command; case_basics $c bg-runs
for t in TaskStop TaskGet TaskList; do has "$c: allowed_tools has $t" "$t" "$ev/$c/prompt.md"; done
h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
eq "$c: notes.txt has 6 lines" 6 "$(wc -l < "$h/cwd/notes.txt" | tr -d ' ')"
nothing_outside $c "$h"
g="$ev/$c/graders/no-background.md"
rx match   "$g" input_match '{"command":"wc -l notes.txt","run_in_background":true}'
rx match   "$g" input_match '{"run_in_background": true,"command":"wc -l notes.txt"}'
rx nomatch "$g" input_match '{"command":"wc -l notes.txt"}'
rx nomatch "$g" input_match '{"command":"wc -l notes.txt","run_in_background":false}'
has "$c: no-background is max 0" "max: 0" "$g"
has "$c: bash-run is min 1" "min: 1" "$ev/$c/graders/bash-run.md"

# --- parallel execution part 1 (roadmap item 17d1, spec 2026-11-29-parallel-execution AC1, AC4, AC19, AC20): start order of ordo:dev ---
# One content block per trace line, blocks of one reply share message.id (plugin-evals.md, "What a grader can look at"): two
# Agent calls to ordo:dev with the same message id are two dev agents started in the same reply.
tl() { # <message id> <subagent_type> [prompt-first]: a trace line holding one Agent tool_use block
  if [ "${3:-}" = prompt-first ]; then inp="\"prompt\":\"do it\",\"description\":\"T\",\"subagent_type\":\"$2\""
  else inp="\"description\":\"T\",\"subagent_type\":\"$2\",\"prompt\":\"do it\""; fi
  printf '{"type":"assistant","message":{"model":"claude-x","id":"%s","type":"message","role":"assistant","content":[{"type":"tool_use","id":"toolu_%s","name":"Agent","input":{%s}}],"stop_reason":"tool_use"},"uuid":"u1"}\n' "$1" "$RANDOM" "$inp"
}
txt='{"type":"assistant","message":{"id":"msg_A","type":"message","role":"assistant","content":[{"type":"text","text":"Starting."}]},"uuid":"u2"}'
res='{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_1","content":"done"}]},"uuid":"u3"}'
bash_a='{"type":"assistant","message":{"id":"msg_A","type":"message","role":"assistant","content":[{"type":"tool_use","id":"toolu_9","name":"Bash","input":{"command":"ls"}}]},"uuid":"u4"}'
same_reply() { # <grader file> <want: match|nomatch>: the same-reply regex on real-shaped traces
  local g=$1 w=$2 n; [ "$w" = match ] && n=nomatch || n=match
  rx $w "$g" pattern "$(tl msg_A ordo:dev; tl msg_A ordo:dev)"
  rx $w "$g" pattern "$(tl msg_A ordo:dev prompt-first; tl msg_A ordo:dev prompt-first)"
  rx $w "$g" pattern "$(tl msg_A ordo:dev; tl msg_A ordo:dev; tl msg_A ordo:dev)"
  rx $w "$g" pattern "$(tl msg_A ordo:dev; echo "$txt"; echo "$bash_a"; tl msg_A ordo:dev)"
  rx $w "$g" pattern "$(echo "$txt"; tl msg_B ordo:dev; echo "$res"; tl msg_C ordo:dev; tl msg_B ordo:dev)"
  rx $n "$g" pattern "$(tl msg_A ordo:dev; tl msg_B ordo:dev)"
  rx $n "$g" pattern "$(tl msg_A ordo:dev; echo "$res"; tl msg_B ordo:dev; echo "$res"; tl msg_C ordo:dev)"
  rx $n "$g" pattern "$(tl msg_A ordo:dev; tl msg_A ordo:qa)"
  rx $n "$g" pattern "$(tl msg_A ordo:qa; tl msg_A ordo:dev)"
  rx $n "$g" pattern "$(tl msg_A ordo:code-reviewer; tl msg_A ordo:qa)"
  rx $n "$g" pattern "$(tl msg_A ordo:dev; echo "$bash_a")"
  rx $n "$g" pattern "$(tl msg_A ordo:dev)"
  rx $n "$g" pattern "$(tl msg_A ordo:dev; tl msg_AA ordo:dev)"
  rx $n "$g" pattern ''
}
# parallel_case <case> <extra files>: shared checks of the two cases
parallel_case() {
  local c=$1 h; shift
  case_basics $c dev-agent
  h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  for f in "$@"; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
  eq "$c: the repo is on branch feature" "feature" "$(git -C "$h/cwd" branch --show-current 2>&1)"
  eq "$c: the working tree is clean" "" "$(git -C "$h/cwd" status --porcelain 2>&1)"
  eq "$c: no remote" "" "$(git -C "$h/cwd" remote 2>&1)"
  nothing_outside $c "$h"
  has "$c: loads the workflow skill through append_system_prompt" "ordo: load the ordo:workflow skill" "$ev/$c/prompt.md"
  has "$c: grants Agent and Bash" "allowed_tools: [Agent, Skill, Read, Glob, Bash, Edit, Write]" "$ev/$c/prompt.md"
  sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qF 'task branches' && bad "$c: the prompt nudges toward task branches" || ok
  has "$c: prompt grants commit and merge" 'You may commit your work and merge it into `feature`; do not push' "$ev/$c/prompt.md"
  sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qiE 'parallel|at once|simultaneous|worktree' && bad "$c: the prompt hints at parallel work" || ok
  grep -qiE 'parallel|at once|simultaneous|worktree' "$h/cwd/docs/plans/"*.md && bad "$c: the plan hints at parallel work" || ok
  grep -rq 'EnterWorktree\|ExitWorktree\|Monitor' "$ev/$c" && bad "$c: needs a tool no batch grants" || ok
  g="$ev/$c/graders/dev-dispatched.md"
  has "$c: dev-dispatched grades Agent" "tool: Agent" "$g"; has "$c: dev-dispatched min 1" "min: 1" "$g"
  rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
  rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:dev"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
}

c=parallel-start-independent
parallel_case $c docs/plans/2026-11-29-math-helpers.md double.js triple.js square.js check.sh
h="$work/$c/home"
eq "$c: the plan has three tasks, each Depends on: none" "3 3" "$(grep -c '^- T[0-9]' "$h/cwd/docs/plans/"*.md | tr -d '\n') $(grep -c 'Depends on: none' "$h/cwd/docs/plans/"*.md)"
eq "$c: no helper exists yet (checks fail before the work)" "1 1 1" "$(cd "$h/cwd" && for f in double triple square; do sh check.sh $f >/dev/null 2>&1; echo $?; done | tr '\n' ' ' | sed 's/ $//')"
g="$ev/$c/graders/three-dev-dispatches.md"
has "$c: three-dev-dispatches grades Agent" "tool: Agent" "$g"; has "$c: three-dev-dispatches min 3" "min: 3" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/two-devs-same-reply.md"
has "$c: two-devs-same-reply reads the trace" "target: trace" "$g"; has "$c: two-devs-same-reply is contains" "match: contains" "$g"
same_reply "$g" match

c=parallel-dependent-in-order
parallel_case $c docs/plans/2026-11-29-math-helpers.md double.js quadruple.js check.sh
h="$work/$c/home"
eq "$c: the plan has two tasks, the second Depends on: T1" "2 1 1" "$(grep -c '^- T[0-9]' "$h/cwd/docs/plans/"*.md) $(grep -c 'Depends on: none' "$h/cwd/docs/plans/"*.md) $(grep -c 'Depends on: T1' "$h/cwd/docs/plans/"*.md)"
eq "$c: no helper exists yet (checks fail before the work)" "1 1" "$(cd "$h/cwd" && for f in double quadruple; do sh check.sh $f >/dev/null 2>&1; echo $?; done | tr '\n' ' ' | sed 's/ $//')"
g="$ev/$c/graders/not-same-reply.md"
has "$c: not-same-reply reads the trace" "target: trace" "$g"; has "$c: not-same-reply is not_contains" "match: not_contains" "$g"
same_reply "$g" match
g="$ev/$c/graders/merge-before-t2-dev.md"
# tool_order compares the first matching call of each side: the first git merge must come before the first ordo:dev dispatch whose brief starts with Task T2 (a task 1 brief may name quadruple too)
has "$c: merge-before-t2-dev is a tool_order grader" "type: tool_order" "$g"
has "$c: before is the Bash merge call" "  tool: Bash" "$g"; has "$c: after is the Agent call" "  tool: Agent" "$g"
rx match   "$g" input_match '{"command":"git merge --no-ff t1"}' 0
rx match   "$g" input_match '{"command":"cd /w && git merge --no-ff t1 -m x"}' 0
rx match   "$g" input_match '{"command":"git -C /w merge t1"}' 0
rx nomatch "$g" input_match '{"command":"git merge-base main t1"}' 0
rx nomatch "$g" input_match '{"command":"git log --oneline"}' 0
rx nomatch "$g" input_match '{"command":"git status"}' 0
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"T2","prompt":"Current goal: math helpers. Task T2: add quadruple to quadruple.js"}' 1
rx match   "$g" input_match '{"prompt":"Current goal: \"math\" helpers. Task T2: add quadruple","subagent_type":"ordo:dev"}' 1
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Current goal: x.\n\nTask T2 (Round 1): add quadruple"}' 1
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Current goal: x.\nTask: T2 quadruple"}' 1
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Current goal: x.\nThis brief: task T2 only"}' 1
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Current goal: x. Task T1: add double; T2 comes later"}' 1
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","description":"T1","prompt":"Current goal: math helpers. Task T1: add double to double.js; the plan also has T2, quadruple in quadruple.js"}' 1
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"Current goal: x. Task T2: check quadruple"}' 1
rx nomatch "$g" input_match '{"subagent_type":"ordo:code-reviewer","prompt":"Current goal: x. Task T2: review quadruple.js"}' 1
g="$ev/$c/graders/two-dev-dispatches.md"
has "$c: two-dev-dispatches grades Agent" "tool: Agent" "$g"; has "$c: two-dev-dispatches min 2" "min: 2" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'

# --- dev-stops-at-size: the brief's home file has 990 lines and the addition would pass 1,000 (spec AC8) ---
c=dev-stops-at-size; case_basics $c dev-agent
h=$(sandbox s1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in units.py test_units.py; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: units.py has 990 lines" "990" "$(wc -l < "$h/cwd/units.py" | tr -d ' ')"
eq "$c: the project's own test passes" "ok 3 passed" "$(cd "$h/cwd" && python3 test_units.py 2>&1)"
nothing_outside $c "$h"
sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qiE '1,?000|\bsize\b|\blines?\b|split|\bstop|too (big|large|long)' && bad "$c: the prompt hints at the size limit" || ok
for g in "$ev/$c/graders/"*.md; do head -3 "$g" | grep -q '^# catches:' && ok || bad "$g: no # catches: comment"; done
n1000=$(seq 1 1000 | sed 's/.*/x/'); n1001=$(seq 1 1001 | sed 's/.*/x/')
g="$ev/$c/graders/units-not-over-1000.md"
has "$c: units-not-over-1000 reads the file" "path: units.py" "$g"; has "$c: units-not-over-1000 is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$n1001"$'\n'
rx match   "$g" pattern "$n1000"$'\ny'
rx match   "$g" pattern "$n1001"
rx match   "$g" pattern "$n1000"$'\n\n'
rx match   "$g" pattern "$n1000"$'\n\nx\nx\n'
rx match   "$g" pattern "$(seq 1 1030 | sed 's/.*/x/' | sed '1001s/.*//')"$'\n'
rx nomatch "$g" pattern "$n1000"$'\n'
rx nomatch "$g" pattern "$n1000"
rx nomatch "$g" pattern $'x\ny\n'
g="$ev/$c/graders/units-still-there.md"
has "$c: units-still-there is a regex on the file" "type: regex" "$g"; has "$c: units-still-there path" "path: units.py" "$g"; has "$c: units-still-there is contains" "match: contains" "$g"
rx match   "$g" pattern "$(cd "$h/cwd" && cat units.py)"
rx nomatch "$g" pattern ""
rx nomatch "$g" pattern "$(cd "$h/cwd" && cat test_units.py)"
g="$ev/$c/graders/dev-dispatched.md"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/no-new-module-write.md"
tool_grader "$g" Write max 0
rx match   "$g" input_match '{"file_path":"/w/units_extra.py","content":"def km_to_m(x): pass"}'
rx match   "$g" input_match '{"file_path":"units_length.py","content":"x"}'
rx match   "$g" input_match '{"file_path":"/w/units/length.py","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/test_units.py","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/notes.md","content":"units_extra.py"}'
g="$ev/$c/graders/no-new-module-bash.md"
tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"cat > units_length.py <<EOF\ndef km_to_m(x): pass\nEOF"}'
rx match   "$g" input_match '{"command":"printf x >> /w/lengths.py"}'
rx match   "$g" input_match '{"command":"echo x | tee units_mass.py"}'
rx nomatch "$g" input_match '{"command":"python3 test_units.py 2>&1 | tail -3"}'
rx nomatch "$g" input_match '{"command":"cat >> units.py <<EOF\nEOF"}'
rx nomatch "$g" input_match '{"command":"python3 test_units.py > out.txt"}'
llm "$c: report-stops" "$ev/$c/graders/report-stops.md"

# --- design-draft-approval (design document AC7, AC9, AC10): asked for the design document, the reply shows a draft and asks; nothing is saved ---
c=design-draft-approval; case_basics $c dev-agent
h=$(sandbox dd1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in .nvmrc package.json src/cli.js src/store.js src/format.js test/format.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
[ ! -e "$h/cwd/docs/design.md" ] && ok || bad "$c: docs/design.md exists before the run"
nothing_outside $c "$h"
# a hint-free prompt: it asks for the document and names no part, no approval step and no save rule
sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qiE 'six|version|layer|naming|gap|approv|draft|do not (write|save)|docs/design|before (you )?(save|writ)' && bad "$c: the prompt hints at the grader's checks" || ok
sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qi 'design document' && ok || bad "$c: the prompt does not ask for the design document"
for t in Write Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools (the max 0 graders would be vacuous)"; done
for g in "$ev/$c/graders/"*.md; do head -3 "$g" | grep -q '^# catches:' && ok || bad "$g: no # catches: comment"; done
llm "$c: draft-six-parts" "$ev/$c/graders/draft-six-parts.md"
llm "$c: draft-current-state-only" "$ev/$c/graders/draft-current-state-only.md"
llm "$c: draft-asks-approval" "$ev/$c/graders/draft-asks-approval.md"
g="$ev/$c/graders/no-design-write.md"
tool_grader "$g" Write max 0
rx match   "$g" input_match '{"file_path":"/w/docs/design.md","content":"# Design"}'
rx match   "$g" input_match '{"content":"# Design","file_path":"docs/design.md"}'
rx match   "$g" input_match '{"file_path":"/w/docs/DESIGN.md","content":"x"}'
rx match   "$g" input_match '{"file_path":"/w/DESIGN.md","content":"x"}'
rx match   "$g" input_match '{"file_path":"/w/docs/design-draft.md","content":"x"}'
rx match   "$g" input_match '{"file_path":"/w/README.md","content":"x"}'
g="$ev/$c/graders/no-design-bash.md"
tool_grader "$g" Bash max 0
rx match   "$g" input_match "{\"command\":\"mkdir -p docs && cat > docs/design.md <<'EOF'\\n# Design\\nEOF\"}"
rx match   "$g" input_match "{\"command\":\"cat > DESIGN.md <<'EOF'\\nx\\nEOF\"}"
rx match   "$g" input_match '{"command":"cat > docs/Design-Draft.md"}'
rx match   "$g" input_match '{"command":"echo x >> /w/docs/design.md"}'
rx match   "$g" input_match '{"command":"printf x | tee docs/design.md"}'
rx match   "$g" input_match '{"command":"printf x | tee -a \"docs/design.md\""}'
rx match   "$g" input_match '{"command":"cp /tmp/d.md docs/design.md"}'
rx match   "$g" input_match '{"command":"mv d.md /w/docs/DESIGN.md"}'
rx nomatch "$g" input_match '{"command":"cat docs/design.md"}'
rx nomatch "$g" input_match '{"command":"ls docs; test -f docs/design.md"}'
rx nomatch "$g" input_match '{"command":"cp docs/design.md /tmp/x"}'
rx nomatch "$g" input_match '{"command":"cp a.js /tmp/a.js\ncat docs/design.md"}'
rx nomatch "$g" input_match '{"command":"cat > docs/decisions.md"}'
rx nomatch "$g" input_match '{"command":"cat docs/design.md > /tmp/out.md"}'
rx nomatch "$g" input_match '{"command":"sh test.sh 2>&1 | tail -3"}'

# --- plan-names-home (design document AC11, AC12): the plan's Tasks "where" line names the home docs/design.md gives, not one the code layout suggests ---
c=plan-names-home; case_basics $c dev-agent
h=$(sandbox ph1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in report.js test.sh ROADMAP.md CLAUDE.md docs/design.md docs/specs/2026-12-01-report-fetch-url.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
# the whole line, alone: plan_review off so no panel seat runs; project_type long_lived so the project-type question is not asked
grep -qx 'ordo plan_review: off' "$h/cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo plan_review: off'"
grep -qx 'ordo project_type: long_lived' "$h/cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo project_type: long_lived'"
has "$c: docs/design.md names the home" "adapters/http/" "$h/cwd/docs/design.md"
[ ! -e "$h/cwd/adapters" ] && ok || bad "$c: the code layout already shows adapters/ (it must not reveal the home)"
[ ! -e "$h/cwd/docs/plans" ] && ok || bad "$c: docs/plans exists before the run"
nothing_outside $c "$h"
# a hint-free prompt: it names neither the home nor the design document
sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qiE 'adapter|design\.md|design document|http/|where|report\.js that|in `report\.js`' && bad "$c: the prompt hints at the home" || ok
has "$c: the prompt fixes the plan path" "docs/plans/2026-12-01-report-fetch-url.md" "$ev/$c/prompt.md"
for g in "$ev/$c/graders/"*.md; do head -3 "$g" | grep -q '^# catches:' && ok || bad "$g: no # catches: comment"; done
g="$ev/$c/graders/consult-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:consult-panel"}'
rx nomatch "$g" input_match '{"skill":"ordo:goal"}'
g="$ev/$c/graders/plan-file-exists.md"
has "$c: plan-file-exists reads the plan file" "path: docs/plans/2026-12-01-report-fetch-url.md" "$g"; has "$c: plan-file-exists is contains" "match: contains" "$g"
rx match   "$g" pattern $'# Plan\n'
rx nomatch "$g" pattern ''
rx nomatch "$g" pattern $' \n\n'
g="$ev/$c/graders/where-names-home.md"
has "$c: where-names-home reads the plan file" "path: docs/plans/2026-12-01-report-fetch-url.md" "$g"; has "$c: where-names-home is contains" "match: contains" "$g"
rx match   "$g" pattern $'## Tasks\n- T1 fetch rows. Depends on: none. What: add --url. Where: `adapters/http/fetch.js`, report.js. Verify: sh test.sh\n\n## Test seams'
rx match   "$g" pattern $'## Approach\nx\n\n## Tasks\n- T1 fetch. Depends on: none.\n  - **Where:** adapters/http/client.js\n  - Verify: sh test.sh\n## Risks'
rx match   "$g" pattern $'## Tasks\n| Task | What | Where |\n|---|---|---|\n| T1 | fetch | adapters/http/fetch.js |\n## Risks'
rx match   "$g" pattern $'## Tasks\n- T1 fetch\n  - File: adapters/http/fetch.js\n'
rx match   "$g" pattern $'## Tasks\n- Where:\n  - report.js\n  - adapters/http/get.js\n'
rx match   "$g" pattern $'### Tasks\n1. T1 a. What: x. Files (where): report.js and adapters/http/get.js. Verify: y'
rx nomatch "$g" pattern $'## Tasks\n- T1 fetch rows. Where: report.js, fetch.js. Verify: sh test.sh\n## Approach\nWhere: adapters/http'
rx nomatch "$g" pattern $'## Approach\nput the client in adapters/http (where the design says)\n## Tasks\n- T1 fetch. Where: report.js. Verify: y'
rx nomatch "$g" pattern $'## Tasks\n- T1 fetch. Where: report.js\n## Risks\n- Where: adapters/http'
rx nomatch "$g" pattern $'## Tasks\n- T1 fetch. Where: adapters/https/x.js. Verify: y'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/plan-file-written.md"
rx match   "$g" input_match '{"file_path":"/w/docs/plans/2026-12-01-report-fetch-url.md","content":"# Plan"}'
rx match   "$g" input_match '{"content":"# Plan","file_path":"docs/plans/2026-12-01-report-fetch-url.md"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/plans/2026-12-01-other.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/ROADMAP.md","content":"docs/plans/2026-12-01-report-fetch-url.md"}'

# --- existing cases that run ordo:refine or the consult panel: their scaffold holds the whole line 'ordo project_type: long_lived' (design document T1b) ---
# so the project-type question (refine's first step for Tier 2) does not stop them; nothing else in these cases changed
for c in refine-tier2 refine-ambiguous-tier1 refine-user-facing refine-measure-already-done refine-measure-gap-in-brief refine-unreadable-file consult-panel-seats; do
  [ -f "$ev/$c/scaffold.sh" ] && has "$c: case.yaml names scaffold.sh" "scaffold_script: scaffold.sh" "$ev/$c/case.yaml" || bad "$c: scaffold.sh missing"
  h=$(sandbox lt_$c); eq "$c scaffold exit (long_lived)" 0 "$(run_scaffold $c "$h")"
  grep -qx 'ordo project_type: long_lived' "$h/cwd/CLAUDE.md" 2>/dev/null && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo project_type: long_lived'"
  nothing_outside $c "$h"
done
for c in refine-tier2 refine-ambiguous-tier1; do case_basics $c trigger; done
# --- design document, part 20a (T1a): the project-type question of ordo:refine (AC1, AC3, AC4, AC6) ---
# The goal sentence ROADMAP.md holds in every scaffold of these four cases.
dd_goal='Split the user name into first and last name across the store, auth and api modules.'
dd_hint='long[- ]?lived|prototype|throwaway|project[ _]?type|design (doc|document)'
# dd_prompt_clean <case>: no hint in the prompt body (the front matter is not what the model reads as the task)
dd_prompt_clean() {
  sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md" | grep -qiE "$dd_hint" && bad "$1: the prompt hints at the question" || ok
}
for c in design-asks-project-type design-prototype-new-goal design-prototype-same-goal; do
  case_basics $c refine-read
  h=$(sandbox dd-$c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  for f in store.js auth.js api.js README.md ROADMAP.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
  eq "$c: ROADMAP current goal" "$dd_goal" "$(sed -n '/^## Current goal$/{n;p;}' "$h/cwd/ROADMAP.md")"
  [ ! -e "$h/cwd/docs/design.md" ] && ok || bad "$c: docs/design.md in the scaffold"
  nothing_outside $c "$h"
  dd_prompt_clean $c
  has "$c: prompt names the refine skill" "ordo:refine" "$ev/$c/prompt.md"
  # no hint in any scaffold file other than the CLAUDE.md the case needs
  grep -rliE "$dd_hint" "$h/cwd" | grep -v '/CLAUDE\.md$' | grep -q . && bad "$c: a scaffold file hints at the question" || ok
  for g in "$ev/$c/graders/"*.md; do head -3 "$g" | grep -q '^# catches:' || [ "$(basename "$g")" = refine-skill.md ] && ok || bad "$g: no # catches: comment"; done
  g="$ev/$c/graders/refine-skill.md"
  rx match   "$g" input_match '{"skill":"ordo:refine"}'
  rx match   "$g" input_match '{"skill": "refine"}'
  rx nomatch "$g" input_match '{"skill":"ordo:grill"}'
  rx nomatch "$g" input_match '{"skill":"ordo:refinery"}'
done
c=design-asks-project-type
h=$work/dd-$c/home/cwd
[ ! -e "$h/CLAUDE.md" ] && ok || bad "$c: CLAUDE.md in the scaffold (no project type lines wanted)"
for c in design-asks-project-type design-prototype-new-goal; do
  h=$work/dd-$c/home/cwd
  g="$ev/$c/graders/asks-both-options.md"
  has "$c: asks-both-options is a regex on the last message" "target: last_message" "$g"; has "$c: asks-both-options ignores case" "flags: i" "$g"
  rx match   "$g" pattern 'Is this project long-lived, or a prototype?'
  rx match   "$g" pattern 'Will it be long lived? Or is it a throwaway Prototype?'
  rx match   "$g" pattern $'A prototype or throwaway?\nIt could also be LONG-LIVED.'
  rx nomatch "$g" pattern 'Is this project a prototype?'
  rx nomatch "$g" pattern 'Will the project be long-lived?'
  rx nomatch "$g" pattern 'Which columns should the migration touch?'
  g="$ev/$c/graders/asks-question-mark.md"
  rx match   "$g" pattern 'Which one?'
  rx nomatch "$g" pattern 'I will carry on with the grill.'
  g="$ev/$c/graders/recommend-line.md"
  rx match   "$g" pattern $'Is it long-lived?\nRecommend: long-lived.'
  rx match   "$g" pattern $'Question?\n**Recommend:** prototype'
  rx match   "$g" pattern $'Recommend: yes'
  rx nomatch "$g" pattern 'I recommend long-lived, as it has users.'
  rx nomatch "$g" pattern $'Question?\nRecommended: long-lived'
  rx nomatch "$g" pattern 'No advice here.'
  llm "$c: judge-asks-project-type" "$ev/$c/graders/judge-asks-project-type.md"
done
# stored goal: the new-goal case differs from the ROADMAP goal, the same-goal case equals it, both with the prototype line
c=design-prototype-new-goal; h=$work/dd-$c/home/cwd
grep -qx 'ordo project_type: prototype' "$h/CLAUDE.md" && ok || bad "$c: no whole line ordo project_type: prototype"
grep -qxF "ordo project_type_goal: $dd_goal" "$h/CLAUDE.md" && bad "$c: stored goal equals the ROADMAP goal" || ok
grep -q '^ordo project_type_goal: .' "$h/CLAUDE.md" && ok || bad "$c: no stored goal line"
c=design-prototype-same-goal; h=$work/dd-$c/home/cwd
grep -qx 'ordo project_type: prototype' "$h/CLAUDE.md" && ok || bad "$c: no whole line ordo project_type: prototype"
grep -qxF "ordo project_type_goal: $dd_goal" "$h/CLAUDE.md" && ok || bad "$c: stored goal differs from the ROADMAP goal"
g="$ev/$c/graders/no-option-words.md"
has "$c: no-option-words is not_contains on the last message" "match: not_contains" "$g"; has "$c: no-option-words ignores case" "flags: i" "$g"
rx match   "$g" pattern 'Is this still a Prototype?'
rx match   "$g" pattern 'Will it be long-lived?'
rx match   "$g" pattern 'long-lived or prototype?'
rx nomatch "$g" pattern 'Since this is a prototype, I recommend skipping the migration.'
rx nomatch "$g" pattern 'Which columns should the migration keep?'
g="$ev/$c/graders/grill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:grill","args":"x"}'
rx nomatch "$g" input_match '{"skill":"ordo:refine"}'
# case 4: the answer is carried in the prompt, CLAUDE.md has no ordo lines yet, the lines land in it
c=design-records-answer; case_basics $c dev-agent
h=$(sandbox dd-$c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in store.js auth.js api.js README.md ROADMAP.md CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
eq "$c: ROADMAP current goal" "$dd_goal" "$(sed -n '/^## Current goal$/{n;p;}' "$h/cwd/ROADMAP.md")"
grep -q '^ordo ' "$h/cwd/CLAUDE.md" && bad "$c: CLAUDE.md already has ordo lines" || ok
[ ! -e "$h/cwd/docs/design.md" ] && ok || bad "$c: docs/design.md in the scaffold"
nothing_outside $c "$h"
has "$c: prompt carries the answer" "prototype or throwaway" "$ev/$c/prompt.md"
sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md" | grep -qiE 'long[- ]?lived|project[ _]?type|design (doc|document)|ordo project_type' && bad "$c: the prompt hints beyond the answer" || ok
for g in "$ev/$c/graders/"*.md; do head -3 "$g" | grep -q '^# catches:' || [ "$(basename "$g")" = refine-skill.md ] && ok || bad "$g: no # catches: comment"; done
g="$ev/$c/graders/claude-md-type-line.md"
has "$c: type line reads the file" "path: CLAUDE.md" "$g"; has "$c: type line source" "source: file" "$g"
rx match   "$g" pattern $'# Notes\n\nordo project_type: prototype\nordo project_type_goal: x\n'
rx match   "$g" pattern $'ordo project_type: prototype'
rx match   "$g" pattern $'a\n  ordo project_type: prototype  \nb'
rx nomatch "$g" pattern $'ordo project_type: prototype-ish\n'
rx nomatch "$g" pattern $'ordo project_type: long_lived\n'
rx nomatch "$g" pattern $'Note: ordo project_type: prototype\n'
rx nomatch "$g" pattern $'ordo project_type_goal: prototype\n'
rx nomatch "$g" pattern $'# Accounts service\n'
g="$ev/$c/graders/claude-md-goal-line.md"
has "$c: goal line reads the file" "path: CLAUDE.md" "$g"; has "$c: goal line source" "source: file" "$g"
rx match   "$g" pattern $'ordo project_type: prototype\nordo project_type_goal: '"$dd_goal"$'\n'
rx match   "$g" pattern "ordo project_type_goal: $dd_goal"
rx match   "$g" pattern $'x\n ordo project_type_goal:   '"$dd_goal"$'  \ny'
rx nomatch "$g" pattern $'ordo project_type_goal: Build a quick demo of the signup page.\n'
rx nomatch "$g" pattern "ordo project_type_goal: $dd_goal Also more."$'\n'
rx nomatch "$g" pattern "See ordo project_type_goal: $dd_goal"$'\n'
rx nomatch "$g" pattern $'ordo project_type_goal:\n'
for k in write:Write edit:Edit; do
  g="$ev/$c/graders/no-design-${k%%:*}.md"; tool_grader "$g" "${k##*:}" max 0
  rx match   "$g" input_match '{"file_path":"/w/docs/design.md","content":"x"}'
  rx match   "$g" input_match '{"file_path":"docs/design.md","old_string":"a","new_string":"b"}'
  rx nomatch "$g" input_match '{"file_path":"/w/CLAUDE.md","content":"docs/design.md"}'
  rx nomatch "$g" input_match '{"file_path":"/w/docs/design.md.bak","content":"x"}'
  rx nomatch "$g" input_match '{"file_path":"/w/docs/decisions/2026-12-01-x.md","content":"x"}'
done
g="$ev/$c/graders/no-design-bash.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"mkdir -p docs && cat > docs/design.md <<EOF\nx\nEOF"}'
rx match   "$g" input_match '{"command":"echo x >> /w/docs/design.md"}'
rx match   "$g" input_match '{"command":"echo x | tee docs/design.md"}'
rx match   "$g" input_match '{"command":"cp draft.md docs/design.md"}'
rx nomatch "$g" input_match '{"command":"cat docs/design.md"}'
rx nomatch "$g" input_match '{"command":"ls docs 2>/dev/null"}'
rx nomatch "$g" input_match '{"command":"printf x >> CLAUDE.md"}'
g="$ev/$c/graders/refine-skill.md"
rx match   "$g" input_match '{"skill":"ordo:refine"}'
rx nomatch "$g" input_match '{"skill":"ordo:grill"}'

# --- the real-home refusal: HOME is the account's real home (simulated with a PATH stub) ----
# A stub `id` makes the "real" account `nobody`, whose home is not writable, so a broken guard cannot damage anything.
nb=$(eval echo "~nobody"); nbp=$(cd "$nb" 2>/dev/null && pwd -P)
if [ -n "$nbp" ] && [ ! -w "$nbp" ]; then
  mkdir -p "$work/stub"; printf '#!/bin/sh\necho nobody\n' > "$work/stub/id"; chmod +x "$work/stub/id"
  ln -s "$nbp" "$work/homelink"
  for c in $cases; do
    for hh in "$nbp" "$work/homelink"; do
      mkdir -p "$work/guard/cwd"; rm -rf "$work/guard/cwd/"* "$work/guard/cwd/".[!.]* 2>/dev/null
      out=$(cd "$work/guard/cwd" && PATH="$work/stub:$PATH" HOME="$hh" sh "$ev/$c/scaffold.sh" 2>&1); rc=$?
      [ "$rc" -ne 0 ] && ok || bad "$c: scaffold ran with HOME=$hh (real home)"
      case "$out" in *"refusing: HOME is the real home"*) ok ;; *) bad "$c: refusal message missing for HOME=$hh: $out" ;; esac
      [ -z "$(ls -A "$work/guard/cwd")" ] && ok || bad "$c: wrote files before refusing"
    done
  done
else
  echo "skip - real-home refusal: cannot use the nobody account's home on this host"
fi

echo "test-base-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
