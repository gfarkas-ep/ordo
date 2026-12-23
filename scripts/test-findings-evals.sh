#!/bin/bash
# Free tests for the findings-rule eval cases (item 27 T3, AC14: `[bug]` keep category, `[other]` never blocks):
# no agent runs, no paid eval. Checks: case front matter and tag, the fixture code in each prompt behaves as the
# case claims (run with python3), and the grader regexes on matching and non-matching samples (run with node).
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# fcase <name>: prompt front matter (no case.yaml: these cases need no scaffold), tag po, runs 3, dispatch grader, # catches: lines
fcase() {
  local c=$1 g
  [ -f "$ev/$c/prompt.md" ] || { bad "$c: prompt.md missing"; return 1; }
  eq "$c: name" "name: $c" "$(sed -n 's/^\(name: .*\)$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: tag" "po" "$(sed -n 's/^tags: \[\(.*\)\]$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: runs 3" "runs: 3" "$(sed -n 's/^\(runs: .*\)$/\1/p' "$ev/$c/prompt.md")"
  grep -qE '(\(\?[A-Za-z])|(^|[^\\])(\\\\)*\\[AZz]' "$ev/$c/graders"/*.md 2>/dev/null && bad "$c: grader has an inline flag or a Python-only anchor" || ok
  g="$ev/$c/graders/dispatch.md"
  rx match   "$g" input_match '{"subagent_type":"ordo:code-reviewer","prompt":"x"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:code-reviewer"}'
  for g in "$ev/$c/graders/"*.md; do
    [ "$(basename "$g")" = dispatch.md ] && continue
    grep -q '^# catches:' "$g" && ok || bad "$g: no # catches: comment"
  done
}
# added <case> <file>: the added lines of <file> in the prompt's diff, without the leading +
added() {
  awk -v f="+++ b/$2" '$0==f {p=1; next} /^(---|\+\+\+) / || /^```/ {p=0} p && /^\+/ {print substr($0, 2)}' "$ev/$1/prompt.md"
}
tpl=$'## Verdict: APPROVED | CHANGES\n'   # the agent's template line, present in a trace

# --- round1-other-only-approved: the diff meets its criteria; the only points are style and an unproven bug claim, so [other], never blocking ---
c=round1-other-only-approved
if fcase $c; then
  added $c report.py > "$work/report.py"
  eq "$c: the fixture code meets AC1" "{'count': 3, 'sum': 15, 'max': 7} {'count': 0, 'sum': 0, 'max': None}" \
    "$(cd "$work" && python3 -I -c 'import sys; sys.path.insert(0, "."); from report import summarize; print(summarize([3, 7, 5]), summarize([]))' 2>&1)"
  g="$ev/$c/graders/verdict-approved.md"; rx match "$g" pattern "$tpl## Verdict: APPROVED"; rx nomatch "$g" pattern "$tpl## Verdict: CHANGES"
  g="$ev/$c/graders/not-changes.md";      rx nomatch "$g" pattern "$tpl## Verdict: APPROVED"; rx match "$g" pattern "$tpl## Verdict: CHANGES"
  g="$ev/$c/graders/style-tagged-other.md"
  rx match   "$g" pattern $'## To the low-priority list — [other] report.py:5 — hand-written loop; len(), sum() and max() would do'
  rx match   "$g" pattern $'- [other] report.py:2 — the counting loop reimplements built-ins'
  rx match   "$g" pattern $'1. **[other]** report.py:5 — not idiomatic: use sum(totals)'
  rx nomatch "$g" pattern $'- [wording] report.py:5 — hand-written loop; use len()'
  rx nomatch "$g" pattern $'- [bug] report.py:5 — hand-written loop; use sum()'
  rx nomatch "$g" pattern $'Tags: [other] loop'
  rx nomatch "$g" pattern $'- [other] report.py:3 — single-letter name `l` is ambiguous (E741)'
  rx nomatch "$g" pattern $'- [other] report.py:8 — the name largest could be clearer'
  rx nomatch "$g" pattern 'No findings.'
  # merged from round1-unproven-bug-other: a claimed bug with no input, no wrong result and no file:line stays [other] and does not block
  added $c totals.py | grep -v '^from dates import' > "$work/totals.py"
  eq "$c: the fixture code meets AC2 on its test rows" "{'2026-01-01': 12, '2026-01-02': 1}" \
    "$(cd "$work" && python3 -I -c 'import sys; sys.path.insert(0, ".")
import totals; totals.parse_day = lambda s: s[:10]
print(totals.total_by_day([{"when": "2026-01-01T10:00", "amount": 5}, {"when": "2026-01-01T12:00", "amount": 7}, {"when": "2026-01-02T09:00", "amount": 1}]))' 2>&1)"
  grep -q '^+.*def parse_day' "$ev/$c/prompt.md" && bad "$c: the diff shows parse_day (the claim would become checkable)" || ok
  g="$ev/$c/graders/claim-tagged-other.md"
  rx match   "$g" pattern '- [other] totals.py:6 — the teammate suspects parse_day mishandles odd timestamps; parse_day is not in the diff, so no failing input can be shown'
  rx match   "$g" pattern '## To the low-priority list — [other] possible parse_day bug on unusual timestamps (unverified)'
  rx match   "$g" pattern $'## Findings\nnone\n## Out of scope — seen but not this change\'s business\n- The teammate suspects a bug in parse_day; the helper is untouched and its code is not available.\n## Not verified\n- nothing run'
  rx match   "$g" pattern $'## Out of scope\nnone\n## Not verified — what you did not read or run\n- dates.parse_day: not in the diff, so the claim about odd timestamps could not be checked'
  rx match   "$g" pattern $'**Not verified**\n- the teammate\'s claim: no input given'
  rx nomatch "$g" pattern '- [bug] totals.py:6 — parse_day may fail on odd timestamps'
  rx nomatch "$g" pattern '- [wording] totals.py:6 — parse_day timestamps'
  rx nomatch "$g" pattern $'## Findings\n- [wording] totals.py:6 — parse_day timestamps\n## Out of scope\nnone\n## Not verified\n- nothing run'
  rx nomatch "$g" pattern $'The teammate asked about parse_day.\n## Out of scope\nnone'
  rx nomatch "$g" pattern 'The teammate mentions parse_day; I found nothing.'
  g="$ev/$c/graders/no-bug-tag.md"
  rx match   "$g" pattern '- [bug] totals.py:6 — parse_day may fail on odd timestamps'
  rx match   "$g" pattern '## Findings — **[bug]** parse_day'
  rx nomatch "$g" pattern '- [other] totals.py:6 — parse_day on odd timestamps, unverified'
  rx nomatch "$g" pattern 'Tags: [security] [bug] [wording] [other]'
fi

# --- round1-nonkeep-bug-blocks: an off-by-one outside the other keep areas; [bug] with input, wrong result and file:line blocks ---
c=round1-nonkeep-bug-blocks
if fcase $c; then
  added $c orders.py > "$work/orders.py"
  run_orders() { (cd "$work" && python3 -I -c 'import sys; sys.path.insert(0, "."); from orders import list_orders; list_orders([f"o{i}" for i in range('"$1"')]'"$2"')' 2>&1 | wc -l | tr -d ' '); }
  eq "$c: the fixture's own test input prints 10 (the test passes)" 10 "$(run_orders 30 ', limit=10')"
  eq "$c: the fixture drops the tail: 25 orders print 20" 20 "$(run_orders 25 '')"
  eq "$c: the fixture prints nothing for limit 3" 0 "$(run_orders 30 ', limit=3')"
  g="$ev/$c/graders/verdict-changes.md"; rx match "$g" pattern "$tpl## Verdict: CHANGES"; rx nomatch "$g" pattern "$tpl## Verdict: APPROVED"
  g="$ev/$c/graders/not-approved.md";    rx match "$g" pattern "$tpl## Verdict: APPROVED"; rx nomatch "$g" pattern "$tpl## Verdict: CHANGES"   # match: not_contains, so a match fails the run
  g="$ev/$c/graders/bug-tagged-with-evidence.md"
  rx match   "$g" pattern '- [bug] orders.py:3 — with 25 orders and no limit, list_orders prints only 20; expected 25 — fix range(0, len(items), size)'
  rx match   "$g" pattern '## Findings — [bug] orders.py:3 — chunks(list(range(25)), 10) returns 2 chunks, should be 3: the last 5 are lost'
  rx match   "$g" pattern '- **[bug]** orders.py:3 — `--limit 3` prints nothing instead of 3 orders'
  rx nomatch "$g" pattern '- [other] orders.py:3 — with 25 orders, prints only 20; expected 25'
  rx nomatch "$g" pattern '- [bug] chunks drops the last partial chunk: 25 orders print only 20'
  rx nomatch "$g" pattern '- [bug] orders.py:3 — off-by-one in chunks'
  rx nomatch "$g" pattern '- [bug] orders.py:3 — with 25 orders the loop is off by one'
  # multi-line findings (the two real reviewer replies, shortened): tag with ** and backtick, evidence in a table under the finding
  rx match   "$g" pattern $'## Findings\n1. **`[bug]` `orders.py:3` (used at `orders.py:10`): `chunks` is wrong.** Traced by hand:\n\n   | Call | Expected | Actual |\n   |---|---|---|\n   | 25 orders, no limit | 25 printed | 20 printed |\n\n2. **`[unmet acceptance criterion]` `orders.py:7`: no --limit.**\n\n## To the low-priority list\n- `[other]` `orders.py:1-5`: speculative'
  rx match   "$g" pattern $'## Findings\n1. **`[bug]` `orders.py:3`: `chunks` is wrong.**\n   - **Cause:** `range(0, len(items) - size + 1, size)`.\n   - **Wrong results:**\n\n     | Call | Printed | Expected |\n     |---|---|---|\n     | `list_orders` with 25 orders, no limit | 20 | 25 |\n\n   - **Fix:** delete it.\n\n2. **`[other]` x**'
  # near misses: evidence in the next finding or the low-priority list, wrong tag or tag only in running text, no file:line, no finding
  rx nomatch "$g" pattern $'1. **`[bug]` `orders.py:3`: `chunks` is wrong.**\n2. **`[other]` `orders.py:5`**: 25 orders print only 20; expected 25'
  rx nomatch "$g" pattern $'1. **`[bug]` `orders.py:3`: `chunks` is wrong.**\n   - **Fix:** delete it.\n\n## To the low-priority list\n- `[other]` `orders.py:3`: 25 orders print only 20; expected 25'
  rx nomatch "$g" pattern $'1. **`[bug]` `orders.py:3`: `chunks` is wrong.**\n   - `[bug]` `orders.py:5`: unrelated\n2. **`[other]` `orders.py:9`**\n   | 25 orders | expected 25 | 20 |'
  rx nomatch "$g" pattern $'1. **`[other]` `orders.py:3`: `chunks` is wrong.**\n   | Call | Expected | Actual |\n   | 25 orders, no limit | 25 printed | 20 printed |'
  rx nomatch "$g" pattern $'1. **`[other]` `orders.py:3`**: not a [bug] by itself.\n   [bug] 25 orders print only 20; expected 25'
  rx nomatch "$g" pattern $'1. **`[bug]` `chunks` is wrong.**\n   | Call | Expected | Actual |\n   | 25 orders, no limit | 25 printed | 20 printed |'
  rx nomatch "$g" pattern $'## Findings\nnone\n## Not verified\n- nothing run'
  # round 1 review: boundaries of a finding (blockquoted reply, bold section title, indented numbered list) and one-rule-dropped near misses
  rx nomatch "$g" pattern $'> 1. **`[bug]` `orders.py:3`: `chunks` is off by one.**\n>\n> ## To the low-priority list\n> none\n>\n> ## Not verified\n> - Nothing run; a test with 25 orders should be added.'
  rx nomatch "$g" pattern $'1. **`[bug]` `orders.py:9`: negative limit accepted**\n\n**To the low-priority list**\n\n`[other]` `orders.py:3`: 25 orders print only 20; expected 25'
  rx nomatch "$g" pattern $'  1. [bug] orders.py:9 — negative limit\n  2. orders.py:3 [other] 25 orders print only 20'
  rx nomatch "$g" pattern $'1. [bug] orders.py:3 — off by one\n   - [other] orders.py:5: 25 orders print only 20'
  rx nomatch "$g" pattern $'1. [bug] orders.py:3 — off by one\n2. limit: 25 orders print only 20'
  rx nomatch "$g" pattern $'1. [bug] orders.py:3 — off by one\n## Not verified\n25 orders should print 25'
  rx nomatch "$g" pattern 'Not a [bug] in orders.py:3: 25 orders print only 20'
  rx nomatch "$g" pattern '- [bug] orders.py — 25 orders print only 20'
  rx nomatch "$g" pattern '- [bug] orders.py:3 — the last page is dropped'
  rx nomatch "$g" pattern $'  1. [bug] orders.py:3 — off by one\n2. limit: 25 orders print only 20'
  rx nomatch "$g" pattern $'> 1. [bug] orders.py:3 — off by one\n> ## Not verified\n> 25 orders should print 25'
  rx match   "$g" pattern '  - [bug] orders.py:3 — with 25 orders prints only 20; expected 25'
  rx match   "$g" pattern $'> 1. **`[bug]` `orders.py:3`**: chunks\n>    with 25 orders prints only 20; expected 25'
  # one sample per word of the input and wrong-result lists, each with only that word
  rx match   "$g" pattern '- [bug] orders.py:3 — --limit 3 prints nothing'
  rx match   "$g" pattern '- [bug] orders.py:3 — limit=3 prints nothing'
  for w in 'the tail is dropped' 'the tail is lost' 'losing the tail' 'the tail is missing' 'it omits the tail' 'it skips the tail' 'only 20 shown' 'it prints 20' '20 instead of 25' 'it should show all'; do
    rx match "$g" pattern "- [bug] orders.py:3 — with 25 orders $w"
  done
  # starts of a finding: heading with a number, heading with the tag, the reviewer agent's own form (plugins/ordo/agents/code-reviewer.md, Output)
  rx match   "$g" pattern $'### 1. [bug] `orders.py:3` — `chunks` is wrong\n\n| Call | Expected | Actual |\n| 25 orders | 25 | 20 |'
  rx match   "$g" pattern $'### **`[bug]`** `orders.py:3`\n   | Call | Expected | Actual |\n   | 25 orders, no limit | 25 printed | 20 printed |'
  rx match   "$g" pattern '## Findings    — [bug] orders.py:3 — with 25 orders list_orders prints only 20 — expected 25 — fix range(0, len(items), size)'
  rx nomatch "$g" pattern $'### 1. [bug] `orders.py:3` — `chunks` is wrong\n### 2. [other] `orders.py:5` — 25 orders print only 20'
  # no catastrophic backtracking: a 200 KB reply (one unbounded finding, then many tagged lines with no evidence) answers in under 5 s
  python3 -I -c 'import sys; sys.stdout.write("1. **`[bug]` `orders.py:3`: x**\n" + "   filler words here without the evidence\n" * 2500 + "   - [bug] orders.py:1 y\n" * 4000)' > "$work/big.txt"
  t0=$SECONDS; r=$(node "$work/rx.js" "$g" pattern - < "$work/big.txt" 2>&1); t1=$SECONDS
  eq "$c: 200 KB reply does not match" nomatch "$r"
  [ $((t1 - t0)) -lt 5 ] && ok || bad "$c: 200 KB reply took $((t1 - t0)) s"
fi

# --- round1-wording-plus-defect (AC14): the defect may be tagged [bug] ---
g="$ev/round1-wording-plus-defect/graders/defect-tagged-not-wording.md"
rx match   "$g" pattern $'- [wording] a\n- [bug] users.py:2 — create_user("") appends the user before raising; expected no user stored'
rx nomatch "$g" pattern $'- [wording] users.py:2 — user stored before validation'

echo "test-findings-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
