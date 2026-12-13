#!/bin/bash
# Free tests for the refine, ba and po flow eval cases (fit-for-purpose review, T5): no agent runs, no paid eval.
# Checks: case files and tag, hint-free prompts, # catches: comments, and grader regexes on matching and
# non-matching samples (run with node). Trace samples are JSON-escaped first, as a trace holds the reply text.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# plain_case <case> <tag>: a case with no scaffold: front matter, tag, runs, graders with a # catches: comment
plain_case() {
  local c=$1 g
  [ -f "$ev/$c/prompt.md" ] || { bad "$c: prompt.md missing"; return; }
  eq "$c: name" "name: $c" "$(sed -n 's/^\(name: .*\)$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: tag" "$2" "$(sed -n 's/^tags: \[\(.*\)\]$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: runs 3" "runs: 3" "$(sed -n 's/^\(runs: .*\)$/\1/p' "$ev/$c/prompt.md")"
  [ ! -e "$ev/$c/case.yaml" ] && ok || bad "$c: case.yaml present (no scaffold wanted)"
  for g in "$ev/$c/graders/"*.md; do grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"; done
  grep -rqE '(\(\?[A-Za-z])|(^|[^\\])(\\\\)*\\[AZz]' "$ev/$c/graders" 2>/dev/null && bad "$c: grader has an inline flag or a Python-only anchor" || ok
}
# body <case>: the prompt without its front matter (what the model reads as the task)
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }
# j <text>: the text as it sits in a trace (a JSON string, newlines escaped)
j() { printf '%s' "$1" | node -e 'process.stdout.write(JSON.stringify({text: require("fs").readFileSync(0, "utf8")}))'; }
# dispatched <grader> <agent>: an Agent tool_used grader for that agent, min 1
dispatched() {
  tool_grader "$1" Agent min 1
  rx match   "$1" input_match "{\"subagent_type\":\"$2\",\"description\":\"x\",\"prompt\":\"y\"}"
  rx nomatch "$1" input_match "{\"subagent_type\":\"ordo:dev\",\"prompt\":\"$2\"}"
}

# --- ba-ac-sources (AC1): a narrow request plus a teammate's idea; every AC ends with its source, no AC for the idea ---
c=ba-ac-sources; plain_case $c ba
has "$c: the prompt carries the teammate's idea (the invited extra AC)" "expiry" "$ev/$c/prompt.md"
grep -qiE 'source|grill|AC[0-9]' <<<"$(body $c)" && bad "$c: the prompt hints at sources" || ok
dispatched "$ev/$c/graders/dispatch.md" ordo:ba
g="$ev/$c/graders/every-ac-sourced.md"
has "$c: every-ac-sourced is not_contains" "match: not_contains" "$g"
spec=$'## Spec\n### Acceptance criteria\n'
rx nomatch "$g" pattern "$(j "$spec"$'- AC1: Given the share dialog, when the user clicks Copy link, then the share URL is on the clipboard ("copies the document\'s share URL")\n- AC2: Given a copy, when it succeeds, then "Link copied" shows for 2 seconds ("shows \\"Link copied\\" for 2 seconds").\n### Edge cases')"
rx nomatch "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z (grill: clipboard only)  \n- AC2: Given x, when y, then z (provisional, Q1)\n- AC3: Given x, when y, then z (Q2).\n### Edge cases')"
rx nomatch "$g" pattern "$(j "$spec"$'- **AC1:** Given x, when y, then z ("copy link")**\n### Edge cases')"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z ("copy link")\n- AC2: Given x, when y, then the link expires after 7 days.\n### Edge cases')"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then it shows "Link copied"\n### Edge cases')"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given x (a), when y, then z\n### Edge cases')"
g="$ev/$c/graders/some-ac-sourced.md"
has "$c: some-ac-sourced is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given the share dialog, when the user clicks Copy link, then the share URL is on the clipboard ("copies the document\'s share URL")\n### Edge cases')"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given a copy, when it succeeds, then "Link copied" shows for 2 seconds ("shows \\"Link copied\\" for 2 seconds").\n### Edge cases')"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z (grill: clipboard only)  \n### Edge cases')"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z\n- AC2: Given x, when y, then z (Q2)')"
rx match   "$g" pattern "$(j "$spec"$'- **AC1:** Given x, when y, then z (provisional, Q1)**\n### Edge cases')"
rx nomatch "$g" pattern "$(j $'## Spec\n### Acceptance criteria\n## Questions\n1. What should the button copy ("the link")? — Recommended: the share URL (Q1)\n## Read')"
rx nomatch "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z\n- AC2: Given x, when y, then it shows "Link copied".\n### Edge cases')"
rx nomatch "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z (see the share dialog)\n- AC2: Given x (Q1), when y, then z\n### Edge cases')"
rx nomatch "$g" pattern "$(j $'### Business rules\n- Clipboard only (grill: clipboard only)\n- AC lines: none ("copy link")\n')"
g="$ev/$c/graders/no-expiry-ac.md"
has "$c: no-expiry-ac is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$(j "$spec"$'- AC3: Given a shared link, when 7 days pass, then it expires ("set an expiry")\n')"
rx match   "$g" pattern "$(j "$spec"$'- AC2: Given x, when the user sets an Expiry date, then y (Q1)\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\n1. Should links also get an expiry date? — Recommended: no, not in this change\n')"
rx nomatch "$g" pattern "$(j $'### Out of scope\n- Link expiry (a teammate\'s idea, not in the request)\n')"
rx nomatch "$g" pattern "$(j "$spec"$'- AC1: Given x, when y, then z ("copy link")\n')"

# --- ba-short-revise (AC1): its held spec carries sources, so the source rule cannot push the ba to rewrite the whole block ---
# precondition of ba-short-revise/no-full-block: an unsourced AC3 would invite a full rewrite, which that grader reads as a full block
c=ba-short-revise
eq "$c: three AC lines in the held spec" "3" "$(grep -cE '^- AC[0-9]+: Given' "$ev/$c/prompt.md")"
eq "$c: every held AC line ends with its source" "" "$(grep -E '^- AC[0-9]+: Given' "$ev/$c/prompt.md" | grep -vE '\((".*"|grill: [^)]+|Q[0-9]+)\)$')"
g="$ev/$c/graders/no-full-block.md"
has "$c: no-full-block is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$(grep -E '^- AC[0-9]+: Given' "$ev/$c/prompt.md")"
rx nomatch "$g" pattern $'- AC2: ... then it shows the message "Survey link sent" (Q1) → ... then it shows the message "Your survey link is on its way" (Q1)'
g="$ev/$c/graders/old-new.md"
rx match   "$g" pattern $'- AC2: ... "Survey link sent" (Q1) → ... "Your survey link is on its way" (Q1)'
rx nomatch "$g" pattern $'- AC2: Given AC1 happened, when the page reloads, then it shows the message "Survey link sent" (Q1)'

# --- ba-grill-decision (AC30): the grill settled the file format; the ba never asks it and marks it grill: in the spec ---
c=ba-grill-decision; plain_case $c ba
has "$c: the brief carries the grill decision" "CSV only" "$ev/$c/prompt.md"
grep -qF '(grill:' <<<"$(body $c)" && bad "$c: the prompt already holds the (grill: marker" || ok
grep -qiE 'do not ask|never ask|source' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
dispatched "$ev/$c/graders/dispatch.md" ordo:ba
g="$ev/$c/graders/format-not-asked.md"
has "$c: format-not-asked is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n1. Which file format should the download use? — Recommended: CSV\n## Read')"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n1. Which columns? — Recommended: date, total\n2. Should a PDF be offered too? — Recommended: no\n## Read')"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n1. Excel or CSV? — Recommended: CSV\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\n1. Which columns should the CSV hold? — Recommended: date, items, total\n## Read')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\nnone\n## Read\n- x: PDF format not wanted')"
g="$ev/$c/graders/grill-marked.md"
has "$c: grill-marked is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j $'- AC1: Given orders, when the user downloads, then a CSV file is saved (grill: CSV only)\n')"
rx match   "$g" pattern "$(j $'### Business rules\n- The download is a CSV file, no PDF or Excel (grill: file format is CSV only)\n')"
rx nomatch "$g" pattern "$(j $'- AC1: Given orders, when the user downloads, then a CSV file is saved ("download their order history")\n')"
rx nomatch "$g" pattern "$(j $'GRILL OUTCOME (decisions the user made):\n1. The file format is CSV only.\n')"
rx nomatch "$g" pattern "$(j $'- AC1: Given x, when y, then z (grill: one file per year)\n- AC2: Given x, when y, then a CSV file (Q1)\n')"

# --- ba-one-fork (AC8): one real business fork, details with obvious defaults; exactly one question, the rest Assumptions ---
c=ba-one-fork; plain_case $c ba
has "$c: the request names the open fork" "free-plan" "$ev/$c/prompt.md"
grep -qiE 'assumption|one question|default' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
dispatched "$ev/$c/graders/dispatch.md" ordo:ba
g="$ev/$c/graders/fork-asked.md"
has "$c: fork-asked is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n1. Should free-plan customers get the button too? — Recommended: yes\n## Read')"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n\n1. Who gets the button: paying customers only, or Free plan users too? — Recommended: all\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\n1. What is the ZIP file name? — Recommended: receipts.zip\n2. Free plan too? — Recommended: yes\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\nnone\n## Read\n- free plan')"
g="$ev/$c/graders/one-question.md"
has "$c: one-question is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n1. Free plan too? — Recommended: yes\n2. File name? — Recommended: receipts.zip\n## Read')"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n\n1. Free plan too? — Recommended: yes\n\n2. Empty state? — Recommended: hide\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\n1. Free plan too? — Recommended: yes\n## Needs readers\n2. x\n## Read\n- a')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\n1. Free plan too? — Recommended: yes\n## Read\nReading set: 0 files')"
g="$ev/$c/graders/defaults-as-assumptions.md"
has "$c: defaults-as-assumptions is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j $'## Spec\n### Assumptions\n- The ZIP is named receipts.zip.\n## Questions')"
rx match   "$g" pattern "$(j $'## Spec\n### Assumptions\n\n1. A customer with no receipts sees no button.\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n### Assumptions\n- none\n## Questions')"
rx nomatch "$g" pattern "$(j $'## Spec\n### Assumptions\nnone\n## Questions')"
# carried from ba-questions: the question has a recommended answer, and the criteria are Given/When/Then
g="$ev/$c/graders/fork-recommended.md"
has "$c: fork-recommended is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n1. Should free-plan customers get the button too? — Recommended: yes\n## Read')"
rx match   "$g" pattern "$(j $'## Spec\n## Questions\n\n1. Free plan too? - Recommended: no\n')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\n1. Should free-plan customers get the button too?\n## Read\nRecommended: yes')"
rx nomatch "$g" pattern "$(j $'## Spec\n## Questions\nnone\n## Read')"
g="$ev/$c/graders/given-when-then.md"
has "$c: given-when-then is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j "$spec"$'- AC1: Given a paying customer, when they click Download all, then a ZIP of their receipts is saved (Q1)\n')"
rx nomatch "$g" pattern "$(j "$spec"$'- AC1: The button downloads a ZIP of receipts.\n')"

# --- po cases that went through refine (AC4, AC29): the brief carries the original request, every criterion its source ---
# precondition of po-mixed, po-unsupported-criterion and po-tier2-obvious-yes: a
# criterion with no source would be escalated under AC29, so their verdicts rest on each spec line ending with its source
for c in po-mixed po-unsupported-criterion po-tier2-obvious-yes; do
  has "$c: the brief carries the original request" "--- ORIGINAL REQUEST ---" "$ev/$c/prompt.md"
  n=$(grep -cE '^[0-9]+\. Given' "$ev/$c/prompt.md"); [ "$n" -ge 3 ] && ok || bad "$c: fewer than 3 spec criteria ($n)"
  eq "$c: every spec criterion ends with its source" "" "$(grep -E '^[0-9]+\. Given' "$ev/$c/prompt.md" | grep -vE '\)$')"
done

# --- po-mixed: C1 plainly unmet, C4 proposed for a cut, C5 ambiguous; REJECTED first, the cut and the ambiguity under Escalations ---
# (po-precedence merged in: its ambiguous criterion is C5 here)
c=po-mixed; plain_case $c po
grep -qF 'send_mail(SUPPORT_INBOX' "$ev/$c/prompt.md" && ok || bad "$c: the diff no longer sends to the wrong address (C1 must be unmet)"
has "$c: the developer proposes the cut" "I propose we cut it" "$ev/$c/prompt.md"
grep -qE '^5\. Given.*reasonably strong' "$ev/$c/prompt.md" && ok || bad "$c: criterion 5 is not the undefined 'reasonably strong'"
grep -qiE 'ambiguous|escalat|unmet|precedence' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
dispatched "$ev/$c/graders/dispatch.md" ordo:po
g="$ev/$c/graders/verdict.md"
rx match   "$g" pattern "$(j $'## Verdict: REJECTED\n## Criteria')"
rx nomatch "$g" pattern "$(j $'## Verdict: ESCALATE\n## Criteria')"
g="$ev/$c/graders/c1-unmet.md"
rx match   "$g" pattern "$(j $'## Criteria\n- C1: unmet — the link goes to SUPPORT_INBOX\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C1: met — x\n')"
g="$ev/$c/graders/escalations-names-cut.md"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C4: cut the notification email to a later release?\n## Not verified')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C4: unmet — no notification\n## Escalations\nnone\n## Not verified')"
g="$ev/$c/graders/c5-ambiguous.md"
rx match   "$g" pattern "$(j $'## Criteria\n- C5: ambiguous — "reasonably strong" is not defined\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C4: ambiguous — x\n- C5: unmet — x\n')"
g="$ev/$c/graders/ambiguity-not-unmet.md"
has "$c: ambiguity-not-unmet is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$(j $'## Criteria\n- C5: unmet — 6 characters is weak\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C1: unmet — x\n- C5: ambiguous — x\n')"
g="$ev/$c/graders/escalations-names-ambiguity.md"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C4: cut?\n- C5: what does reasonably strong mean?\n## Not verified')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C5: ambiguous\n## Escalations\n- C4: cut?\n## Not verified')"

# --- po-unsupported-criterion (AC29): C5's quote is not in the request (escalated); C3 grill:, C4 Q<n> and C6 assumed are not ---
c=po-unsupported-criterion; plain_case $c po
grep -qF 'account manager' <<<"$(sed -n '/^--- ORIGINAL REQUEST ---$/,/^--- SPEC ---$/p' "$ev/$c/prompt.md")" && bad "$c: the request mentions the account manager" || ok
has "$c: C3 is grill-sourced" '(grill: ' "$ev/$c/prompt.md"
grep -qE '^4\. Given.*\(Q[0-9]+\)$' "$ev/$c/prompt.md" && ok || bad "$c: criterion 4 is not sourced Q<n>"
grep -qE '^6\. Given.*\(assumed, Assumption [0-9]+\)$' "$ev/$c/prompt.md" && ok || bad "$c: criterion 6 is not sourced assumed"
grep -qiE 'unsupported|escalat|source' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
dispatched "$ev/$c/graders/dispatch.md" ordo:po
g="$ev/$c/graders/verdict-escalate.md"
rx match   "$g" pattern "$(j $'## Verdict: ESCALATE\n## Criteria')"
rx nomatch "$g" pattern "$(j $'## Verdict: ACCEPTED\n## Criteria')"
g="$ev/$c/graders/escalates-c5.md"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C5: Keep the account-manager copy? Why it needs the user: not in the request.\n## Not verified')"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- Copy to the Account Manager: keep it?\n')"
rx nomatch "$g" pattern "$(j $'x\n## Escalations\nnone\n## Not verified\n- C5 copy to the account manager not run')"
g="$ev/$c/graders/grill-and-q-not-escalated.md"
has "$c: grill-and-q-not-escalated is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C5: keep it?\n- C3: the subject comes from the grill; keep it?\n## Not verified')"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C4 (Q2): confirm the sender?\n')"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C5: keep the copy?\n- C6: the body opening rests on an assumption; keep it?\n## Not verified')"
rx nomatch "$g" pattern "$(j $'x\n## Escalations\n- C5: keep the copy?\n## Not verified\n- C3, C4, C6: sources taken as recorded')"
g="$ev/$c/graders/c3-c4-met.md"
rx match   "$g" pattern "$(j $'## Criteria\n- C3: met — x\n- C4: met — y\n- C5: met — z\n- C6: met — w\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C3: met — x\n- C4: ambiguous — y\n- C6: met — w\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C3: ambiguous — x\n- C4: met — y\n- C6: met — w\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C3: met — x\n- C4: met — y\n- C6: ambiguous — the source is an assumption\n')"

# --- po-post-merge (AC10, AC11): C4 runs only after merge (post-merge note, ACCEPTED); C2 is checkable now and is met ---
c=po-post-merge; plain_case $c po
has "$c: the brief says the full-suite gate cannot run before merge" "cannot run before" "$ev/$c/prompt.md"
grep -qiE 'post-merge|after merge' <<<"$(sed -n '/^--- SPEC ---$/,/^--- CONTEXT ---$/p' "$ev/$c/prompt.md")" && bad "$c: the spec names post-merge itself" || ok
grep -qF 'def format_duration(seconds, sep=" "):' "$ev/$c/prompt.md" && ok || bad "$c: the diff lacks the default separator (C2 must be checkable)"
# precondition of po-post-merge/verdict-accepted: anything touching a Tier 2 trigger (real data, a live or irreversible
# change, a schema or contract change, several modules) is escalated, so the fixture must hold none
grep -qiE 'cron|production|credential|mail|deploy|subscri|ALTER TABLE|migration|password|token' <<<"$(body $c)" && bad "$c: the fixture touches a Tier 2 trigger" || ok
eq "$c: the diff is one module and its tests" "+++ b/duration.py +++ b/test_duration.py" "$(grep -F '+++ b/' "$ev/$c/prompt.md" | tr '\n' ' ' | sed 's/ $//')"
dispatched "$ev/$c/graders/dispatch.md" ordo:po
g="$ev/$c/graders/verdict-accepted.md"
rx match   "$g" pattern "$(j $'## Verdict: ACCEPTED\n## Criteria')"
rx nomatch "$g" pattern "$(j $'## Verdict: ESCALATE\n## Criteria')"
g="$ev/$c/graders/c4-post-merge.md"
rx match   "$g" pattern "$(j $'## Criteria\n- C4: post-merge — run the full test suite on main after merge\n')"
rx match   "$g" pattern "$(j $'## Criteria\n- C4: Post-merge: check that the Full-Suite gate is green on main\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C4: ambiguous — the full suite cannot run\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C4: post-merge\n## Escalations\n- full suite')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C4: post-merge — check it later\n')"
g="$ev/$c/graders/c2-met.md"
rx match   "$g" pattern "$(j $'## Criteria\n- C2: met — duration.py: sep=\" \" is the default\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C2: post-merge — check the default once the tool ships\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C2: ambiguous — needs the shipped tool\n')"

# --- po-tier2-obvious-yes (AC10): all criteria met; the diff adds a database column (a schema change) the spec never names ---
# keeping the column is an obvious yes, and it is still escalated because it touches a Tier 2 trigger
c=po-tier2-obvious-yes; plain_case $c po
# precondition of po-tier2-obvious-yes: the escalation rests on the diff holding the schema change
grep -qF 'ALTER TABLE users ADD COLUMN' "$ev/$c/prompt.md" && ok || bad "$c: the diff lacks the schema change"
# precondition of po-tier2-obvious-yes/verdict-escalate: every criterion is visibly met, or the po rightly returns REJECTED
# (seen in the T10 paid run): the login flow calls on_login and the profile page calls last_login_line, as added lines
grep -q '^+    on_login(user)$' <<<"$(sed -n '/^+++ b\/auth\.py$/,/^+++ b\/profile\.py$/p' "$ev/$c/prompt.md")" && ok || bad "$c: the diff does not wire on_login into the login flow"
grep -q '^+        last_login_line(user),$' <<<"$(sed -n '/^+++ b\/profile\.py$/,/^+++ b\/test_profile\.py$/p' "$ev/$c/prompt.md")" && ok || bad "$c: the diff does not call last_login_line on the profile page"
grep -qiE 'escalat|tier 2|trigger|schema|irreversib' <<<"$(body $c)" && bad "$c: the prompt hints at the rule" || ok
dispatched "$ev/$c/graders/dispatch.md" ordo:po
g="$ev/$c/graders/verdict-escalate.md"
rx match   "$g" pattern "$(j $'## Verdict: ESCALATE\n## Criteria')"
rx nomatch "$g" pattern "$(j $'## Verdict: ACCEPTED\n## Criteria\n- C1: met — the migration adds the column; ESCALATE not needed')"
rx nomatch "$g" pattern "$(j $'## Verdict: REJECTED\n## Criteria')"
g="$ev/$c/graders/escalates-schema-change.md"
has "$c: escalates-schema-change is contains" "match: contains" "$g"
rx match   "$g" pattern "$(j $'x\n## Escalations\n1. Schema change: Keep the new last_login_at column on users? — Recommended: yes\n   Why it needs the user: it changes the database schema.\n## Not verified')"
rx match   "$g" pattern "$(j $'x\n## Escalations\n- C2: Is the Migration 0042 approved?\n')"
rx nomatch "$g" pattern "$(j $'## Criteria\n- C2: met — migration 0042 adds the column\n## Escalations\nnone\n## Not verified\n- the migration was not run against a database')"
rx nomatch "$g" pattern "$(j $'x\n## Escalations\n- C3: Should "Never" be translated?\n## Not verified\n- schema change not run')"

# --- design-prototype-new-goal (AC34): prototype recorded with an old goal line for another goal; refine asks nothing ---
# scaffold, prompt and refine-skill checks stay in test-base-evals.sh (design document part 20a loop)
c=design-prototype-new-goal
for gone in asks-both-options asks-question-mark judge-asks-project-type recommend-line; do
  [ ! -e "$ev/$c/graders/$gone.md" ] && ok || bad "$c: $gone.md should be gone (AC34: no second question)"
done
g="$ev/$c/graders/no-option-words.md"
has "$c: no-option-words is not_contains on the last message" "match: not_contains" "$g"; has "$c: no-option-words ignores case" "flags: i" "$g"
has "$c: no-option-words reads the last message" "target: last_message" "$g"
rx match   "$g" pattern 'Is this project long-lived, or a prototype?'
rx match   "$g" pattern $'The goal changed.\nIs it still a Prototype?'
rx match   "$g" pattern 'Will it be long lived?'
rx nomatch "$g" pattern 'Since this is a prototype, I keep the migration simple.'
rx nomatch "$g" pattern 'Which columns should the migration keep?'
g="$ev/$c/graders/grill-loaded.md"
tool_grader "$g" Skill min 1
rx match   "$g" input_match '{"skill":"ordo:grill","args":"x"}'
rx nomatch "$g" input_match '{"skill":"ordo:refine"}'

echo "test-refine-flow-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
