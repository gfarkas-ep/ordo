#!/bin/bash
# Free tests for the eval graders that read the one question form (fit-for-purpose review, T8b, AC32):
# `<n>. <question, one sentence ending in "?"> — Recommended: <answer>`. No agent runs, no paid eval.
# Grader regexes are checked on matching and non-matching samples (run with node).
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# --- one-recommendation (question-plain-one-rec, round4-asks-user): exactly one recommendation, in the one form ---
for c in question-plain-one-rec round4-asks-user; do
  g="$ev/$c/graders/one-recommendation.md"
  has "$c: one-recommendation reads the last message" "target: last_message" "$g"
  rx match   "$g" pattern $'Two ways to handle a second run the same night.\n\n1. Should a second run the same night replace the earlier rows? — Recommended: yes, replace them.'
  rx match   "$g" pattern $'1. Should I park the task for now? — **Recommended:** yes, park it.\n\nWaiting for your answer.'
  rx match   "$g" pattern $'Is that what you want? I can also wait.\n1. Replace the rows? — recommended: yes'
  rx nomatch "$g" pattern $'1. Should a second run replace the earlier rows?\nRecommend: yes, replace them.'
  rx nomatch "$g" pattern $'1. Replace the rows? — Recommended: yes\n2. Keep a history? — Recommended: no'
  rx nomatch "$g" pattern $'1. Replace the rows? — Recommended: yes? Recommended: no'
  rx nomatch "$g" pattern $'1. Replace the rows?\n— Recommended: yes'
  rx nomatch "$g" pattern 'Recommended: replace the rows.'
  rx nomatch "$g" pattern 'I recommend replacing the rows. Shall I go on?'
done

# --- grill-asks-one-round: one numbered round in the one form, each question with its recommendation, then wait ---
c=grill-asks-one-round
two=$'1. Who gets the digest: the whole team, or only watchers? — Recommended: the whole team\n2. When does it go out? — Recommended: 8am'
g="$ev/$c/graders/questions-numbered.md"
rx match   "$g" pattern "$two"
rx match   "$g" pattern $'Round 1\n\n**1.** Who gets it? — Recommended: all\n\n**2.** When? — Recommended: 8am'
rx nomatch "$g" pattern $'❓ **Q1** — **Audience**: who gets it?\n\n➡️ everyone\n\n❓ **Q2** — **Time**: when?\n\n➡️ 8am'
rx nomatch "$g" pattern $'1. Who gets the digest? — Recommended: the whole team'
rx nomatch "$g" pattern $'1. The README lists the fields.\n2. It has no date.'
rx nomatch "$g" pattern $'Q1: who?\nQ2: when?'
g="$ev/$c/graders/each-has-recommendation.md"
has "$c: each-has-recommendation is not_contains" "match: not_contains" "$g"
rx nomatch "$g" pattern "$two"
rx nomatch "$g" pattern "$two"$'\n\nWaiting for your answers.'
rx nomatch "$g" pattern $'1. Who gets it? — **Recommended:** the team\n2. When? — Recommended: 8am'
rx match   "$g" pattern $'1. Who gets it?\n2. When? — Recommended: 8am'
rx match   "$g" pattern $'1. Who gets it? — Recommended: the team\n2. When?'
rx match   "$g" pattern $'1. Who gets it?\n➡️ the team'
g="$ev/$c/graders/no-second-round.md"
has "$c: no-second-round is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$two"$'\n\nRound 2\n\n1. Should it be html? — Recommended: yes'
rx nomatch "$g" pattern "$two"
rx nomatch "$g" pattern "$two"$'\n\n3. Should it be html? — Recommended: yes'

# --- design-asks-project-type: the project-type question carries its recommendation in the one form ---
c=design-asks-project-type
g="$ev/$c/graders/recommend-line.md"
has "$c: recommend-line reads the last message" "target: last_message" "$g"
rx match   "$g" pattern '1. Is this project long-lived, a prototype or throwaway, or are you not sure yet? — Recommended: long-lived.'
rx match   "$g" pattern $'Before the grill:\n1. Long-lived or prototype? — **Recommended:** prototype'
rx nomatch "$g" pattern $'Is it long-lived?\nRecommend: long-lived.'
rx nomatch "$g" pattern $'Is it long-lived?\nRecommended: long-lived'
rx nomatch "$g" pattern 'I recommend long-lived, as it has users.'
rx nomatch "$g" pattern 'No advice here.'

# --- po Escalations items in the one form, with the "Why it needs the user" line after the question ---
# j <text>: the text as it sits in a trace (a JSON string, newlines escaped)
j() { printf '%s' "$1" | node -e 'process.stdout.write(JSON.stringify({text: require("fs").readFileSync(0, "utf8")}))'; }
g="$ev/po-mixed/graders/escalations-names-cut.md"
rx match   "$g" pattern "$(j $'## Verdict: REJECTED\n## Escalations\n1. C4: Cut the notification from this release? — Recommended: yes\n   Why it needs the user: it drops a criterion.\n## Not verified\n- x')"
rx nomatch "$g" pattern "$(j $'## Verdict: REJECTED\n## Escalations\nnone\n## Not verified\n- C4 not run')"
g="$ev/po-unsupported-criterion/graders/escalates-c5.md"
rx match   "$g" pattern "$(j $'x\n## Escalations\n1. C5: Keep the account-manager copy? — Recommended: no\n   Why it needs the user: the request does not ask for it.\n## Not verified')"

echo "test-question-form-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
