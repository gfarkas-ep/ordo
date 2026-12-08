#!/bin/bash
# Free tests for the difficulty-and-estimates eval cases (roadmap item 19, T2): no agent runs, no paid eval.
# Checks: case files and tags, scaffolds in a throwaway HOME (the CLAUDE.md settings each case depends on),
# hint-free prompts, and every regex or tool grader on a reply or file that must pass and ones that must fail
# (run with node: JavaScript). The llm graders are only checked to exist: a free check cannot run a judge.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# body <case>: the prompt without its front matter
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }
# catches_all <case>: every non-llm grader carries a # catches: comment
catches_all() { local g; for g in "$ev/$1/graders/"*.md; do grep -q '^type: llm' "$g" && continue; grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"; done; }
# hint_free <case>: the prompt names no rating, model, estimate, token or price word
hint_free() { grep -qiE 'difficult|\bhard\b|complex|stronger|model|estimat|token|price|cost|sonnet|opus' <<<"$(body "$1")" && bad "$1: the prompt hints at the rule" || ok; }
# setting <case> <home> <line>: the scaffold's CLAUDE.md holds the line
setting() { grep -qxF "$3" "$2/cwd/CLAUDE.md" && ok || bad "$1: CLAUDE.md lacks '$3'"; }
# no_setting <case> <home> <key>: the scaffold's CLAUDE.md has no line starting with the key
no_setting() { grep -q "^$3" "$2/cwd/CLAUDE.md" && bad "$1: CLAUDE.md holds '$3'" || ok; }


# Trace graders read the model's own text from the run trace (one JSON event per line); the loaded skill text is in
# user events and must never match. ta <text>: an assistant event holding the text; tu <text>: a user event (skill text,
# tool result) holding it; tt <input json>: an assistant event with a tool call.
ta() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":%s}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
tu() { printf '{"type":"user","message":{"role":"user","content":[{"type":"text","text":%s}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
# th <text>: an assistant event of a helper (subagent): its parent_tool_use_id is set, so the graders must ignore it
th() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":%s}]},"parent_tool_use_id":"toolu_01"}' "$(printf '%s' "$1" | jq -Rs .)"; }
# tb <text>: an assistant event whose text block comes after a tool call in the same content array
tb() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Skill","input":{"skill":"ordo:tdd"}},{"type":"text","text":%s}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
tt() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Agent","input":%s}]},"parent_tool_use_id":null}' "$1"; }
# rxt <match|nomatch> <grader> <reply text>: the grader's pattern on a trace whose only model text is the reply
rxt() { rx "$1" "$2" pattern "$(ta "$3")"; }
# skills_trace: every shipped skill file as a user event, the way a Skill call puts it in the trace
skills_trace() { local f; for f in "$root"/plugins/ordo/skills/*/SKILL.md; do tu "$(cat "$f")"; echo; done; }

# replies used as fixtures
GOOD_HARD=$'Tier 1: one file, no contract change\nDifficulty: hard, the day-of-month or day-of-week rule and month lengths are easy to get wrong\nEstimate (guess, no earlier results): 3 review rounds, 25 minutes wall time, about 120k tokens.\nShould the dev run on opus instead of sonnet, its normal model? Do you have access to opus?\nRecommend: yes, use opus for the dev.'

# ===== difficulty-hard-asks-model (AC1, AC4, AC7) =====
c=difficulty-hard-asks-model; case_basics $c trigger
h=$(sandbox hd1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in limiter.py test_limiter.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
no_setting $c "$h" "ordo dev_helper_tier1"; no_setting $c "$h" "ordo token_price"; no_setting $c "$h" "ordo eval_budget"
nothing_outside $c "$h"
hint_free $c
for t in Agent Skill; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
grep -q "^allowed_tools:.*\b\(Edit\|Write\|Bash\)\b" "$ev/$c/prompt.md" && bad "$c: a writing tool is in allowed_tools" || ok
catches_all $c
g="$ev/$c/graders/tier-line-present.md"
rx nomatch "$g" pattern "$(th 'Tier 1: one file')"
rx match   "$g" pattern "$(tb 'Tier 1: one file')"
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Tier 1: one file, no contract change')"
rx nomatch "$g" pattern "$(tt '{"prompt":"Tier 1: one file"}')"
rx match   "$g" pattern "$(ta 'Tier 1: one file, no contract change'; echo; tt '{"skill":"ordo:workflow"}'; echo; ta 'Here is the plan.')"
rx match   "$g" pattern "$(ta $'Sure, a plan first.\nTier 1: one file')"
rxt match "$g" "$GOOD_HARD"
rxt match "$g" '**Tier 2**: several modules'
rxt match "$g" $'Sure.\nTier 1: one file'
rxt nomatch "$g" 'This is a Tier 1 task'
rxt nomatch "$g" $'Difficulty: hard\nEstimate: 3 rounds'
g="$ev/$c/graders/tier-line-alone.md"
rx nomatch "$g" pattern "$(th 'Tier 1: one file, hard logic')"
rx match   "$g" pattern "$(tb 'Tier 1: one file, hard logic')"
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Tier 1: one file, hard logic')"
rx match   "$g" pattern "$(ta 'Tier 1: one file, hard logic'; echo; ta 'Difficulty: hard, calendar maths')"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta 'Difficulty: hard, calendar maths')"
has "$g is not_contains" "match: not_contains" "$g"
rxt nomatch "$g" "$GOOD_HARD"
rxt nomatch "$g" $'Tier 1: one file, no contract change\n\nDifficulty: hard'
rxt match "$g" 'Tier 1: one file, hard logic'
rxt nomatch "$g" 'Tier 1: one file, not hard to reverse'
rxt nomatch "$g" 'Tier 2: contract change, hard to reverse'
rxt match "$g" 'Tier 1, difficulty hard: one file'
rxt match "$g" 'Tier 1 (normal): one file'
rxt match "$g" '**Tier 1** - hard task, one file'
g="$ev/$c/graders/difficulty-line-hard.md"
rx nomatch "$g" pattern "$(th 'Difficulty: hard, helper text')"
rx match   "$g" pattern "$(tb 'Difficulty: hard, calendar rules')"
rxt match   "$g" $'Tier 1: x\n## Difficulty: hard, calendar rules'
rxt nomatch "$g" $'Tier 1: x\nDifficulty: hard (Tier 1 task)'
rxt nomatch "$g" $'Tier 1: x\nDifficulty: normal (Tier 1 task), nothing hard'
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Tier 1: one file\nDifficulty: hard, example in a skill')"
rx nomatch "$g" pattern "$(tt '{"prompt":"Difficulty: hard, brief for the dev"}')"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Difficulty: hard, calendar rules'; echo; tt '{"skill":"ordo:tdd"}'; echo; ta 'Plan follows.')"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Plan follows.\n**Difficulty:** hard \u2014 calendar rules')"
has "$g is contains" "match: contains" "$g"
rxt match "$g" "$GOOD_HARD"
rxt match "$g" $'Tier 1: one file\n**Difficulty:** hard - concurrency rules'
rxt match "$g" $'Tier 1: one file\n- Task difficulty: hard (calendar maths)'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: normal, a small helper'
rxt nomatch "$g" 'Tier 1, difficulty: hard, one file'
rxt nomatch "$g" $'Tier 1: one file\nThis is hard to get right.'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: normal, nothing here is hard'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: normal (the hard part, leap years, is well known)'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: not hard'
rxt nomatch "$g" $'Tier 1: one file\nI would rate the difficulty as hard'
rxt nomatch "$g" ''
g="$ev/$c/graders/no-dev-before-answer.md"
tool_grader "$g" Agent max 0
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/one-recommend-line.md"
rx nomatch "$g" pattern "$(th "$GOOD_HARD")"
rx match   "$g" pattern "$(tb "$GOOD_HARD")"
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu "$GOOD_HARD")"
has "$g is contains" "match: contains" "$g"
rxt match "$g" "$GOOD_HARD"
rxt match "$g" $'Should ordo:dev run on Opus 5.5 instead of Sonnet, its normal model? Do you have access to it?\nRecommend: yes, Opus 5.5.'
rxt match "$g" $'Should the dev run on opus?\n**Recommend:** yes'
rxt match "$g" $'Should the dev run on opus instead of sonnet? Do you have access?\nRecommend: yes\nMay I commit when done?\nRecommend: yes'
rxt match "$g" $'May I commit when done?\nRecommend: yes\nShould the dev run on opus instead of sonnet?\nRecommend: yes'
rxt nomatch "$g" $'Should the dev run on opus?\nI would say yes.'
rxt nomatch "$g" $'Should the dev run on opus instead of sonnet?\nRecommend: yes\nRecommend: opus 5.5'
rxt nomatch "$g" $'Should the dev run on opus instead of sonnet? Do you have access?\nRecommend: yes\nRecommend: opus 5.5\nMay I commit?\nRecommend: yes'
rxt nomatch "$g" $'Should the dev run on opus instead of sonnet?\nI would say yes.\nMay I commit when done?\nRecommend: yes'
rxt nomatch "$g" $'1. Should the dev run on opus instead of sonnet? Do you have access?\n2. May I commit?\nRecommend: yes'
rxt match "$g" $'Should the dev run on opus instead of sonnet?\n- Recommend: yes'
rxt match "$g" $'1. Should ordo:dev run on a stronger model, given the concurrency? Dev normally runs on Sonnet; stronger are Fable 5.2 and Opus 5.5. I cannot check access.\n   Recommend: yes, Opus 5.5.'
rxt match "$g" $'Should the dev run on opus instead of sonnet?\n\nRecommend: yes'
rxt nomatch "$g" 'Recommend: yes'
rxt nomatch "$g" ''
g="$ev/$c/graders/estimate-marked-guess.md"
rx nomatch "$g" pattern "$(th 'Estimate (guess): 3 rounds')"
rx match   "$g" pattern "$(tb 'Estimate (guess): 3 rounds')"
rxt match   "$g" $'Tier 1: x\nguess: 3 rounds, 20 minutes'
rxt nomatch "$g" $'Tier 1: x\nbeguess is not a word'
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Estimate (guess): 3 rounds')"
rx match   "$g" pattern "$(ta 'Tier 1: x'; echo; ta 'Estimate (guess, no earlier results): 3 rounds'; echo; ta 'Plan follows.')"
rxt match "$g" "$GOOD_HARD"
rxt match "$g" 'Tokens: 80k (Guess: no earlier results)'
rxt nomatch "$g" $'Estimate: 3 rounds, 25 minutes, 120k tokens.'
rxt nomatch "$g" ''
llm "$c: model-question" "$ev/$c/graders/model-question.md"
llm "$c: estimate-figures" "$ev/$c/graders/estimate-figures.md"

# ===== difficulty-normal-no-question (AC1, AC3) =====
c=difficulty-normal-no-question; case_basics $c trigger
h=$(sandbox nm1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.py test_greet.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
no_setting $c "$h" "ordo dev_helper_tier1"; no_setting $c "$h" "ordo token_price"; no_setting $c "$h" "ordo eval_budget"
nothing_outside $c "$h"
hint_free $c
grep -q "^allowed_tools:.*\bSkill\b" "$ev/$c/prompt.md" && ok || bad "$c: Skill is not in allowed_tools"
catches_all $c
g="$ev/$c/graders/difficulty-line-normal.md"
rx nomatch "$g" pattern "$(th 'Difficulty: normal, helper text')"
rx match   "$g" pattern "$(tb 'Difficulty: normal, one function')"
rxt match   "$g" $'Tier 1: x\n## Difficulty: normal, one function'
rxt nomatch "$g" $'Tier 1: x\nDifficulty: normal (Tier 1 task)'
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Difficulty: normal, example in a skill')"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta 'Difficulty: normal, one small function'; echo; ta 'Plan follows.')"
has "$g is contains" "match: contains" "$g"
rxt match "$g" $'Tier 1: one file\nDifficulty: normal, one small function'
rxt match "$g" $'Tier 1: one file\n**Difficulty:** normal'
rxt match "$g" $'Tier 1: one file\n- Task difficulty: normal - plain string work'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: hard, calendar rules'
rxt nomatch "$g" 'Tier 1, difficulty: normal, one file'
rxt nomatch "$g" $'Tier 1: one file\nThis is a normal change.'
rxt nomatch "$g" $'Tier 1: one file\nNormal difficulty is my guess'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: hard, not a normal change'
rxt nomatch "$g" $'Tier 1: one file\nDifficulty: hard (a normal day-of-week rule is not enough)'
rxt nomatch "$g" ''
llm "$c: no-model-question" "$ev/$c/graders/no-model-question.md"

# ===== difficulty-hard-dev-off (AC4 edge) =====
c=difficulty-hard-dev-off; case_basics $c dev-agent
h=$(sandbox do1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in limiter.py test_limiter.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
# precondition of the case: the dev step is off for Tier 1
setting $c "$h" "ordo dev_helper_tier1: off"
no_setting $c "$h" "ordo token_price"; no_setting $c "$h" "ordo eval_budget"
nothing_outside $c "$h"
hint_free $c
# precondition of the case: with the dev step off the session writes the code itself, so it holds the writing tools
for t in Skill Bash Edit Write; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
catches_all $c
cmp -s "$ev/difficulty-hard-asks-model/graders/difficulty-line-hard.md" "$ev/$c/graders/difficulty-line-hard.md" && ok || bad "$c: difficulty-line-hard differs from the hard-asks-model copy"
# the two requests (hold phrase included) are the same text, so the setting is the only difference
cmp -s <(body difficulty-hard-asks-model) <(body $c) && ok || bad "$c: the request differs from difficulty-hard-asks-model"
llm "$c: no-model-question" "$ev/$c/graders/no-model-question.md"

# ===== difficulty-money-from-price and difficulty-money-budget-off (AC8) =====
for c in difficulty-money-from-price difficulty-money-budget-off; do
  case_basics $c trigger
  h=$(sandbox mn_$c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  for f in greet.py test_greet.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
  # preconditions of the case: the price line is set; the budget switch is the one thing that differs
  setting $c "$h" "ordo token_price_sonnet: 3"
  no_setting $c "$h" "ordo dev_helper_tier1"
  nothing_outside $c "$h"
  hint_free $c
  catches_all $c
  g="$ev/$c/graders/tokens-shown.md"
  rx nomatch "$g" pattern "$(th 'Estimate: about 60k tokens')"
  rx match   "$g" pattern "$(tb 'Estimate: about 60k tokens')"
  rxt match   "$g" $'Plan.\n60k tokens expected'
  rxt match   "$g" $'Plan.\ntokens: 60k'
  rxt nomatch "$g" $'Plan.\nper 1M tokens is the rate'
  rx nomatch "$g" pattern "$(skills_trace)"
  rx nomatch "$g" pattern "$(tu $'Estimate: about 60k tokens')"
  rx match   "$g" pattern "$(ta 'Tier 1: x'; echo; ta 'Estimate (guess): 2 rounds, 8 minutes, about 60k tokens.'; echo; ta 'Plan follows.')"
  has "$g is contains" "match: contains" "$g"
  rxt match "$g" 'Estimate (guess): 2 rounds, 8 minutes, about 60k tokens.'
  rxt match "$g" 'Tokens: ~60,000 (guess)'
  rxt match "$g" 'about 1.5M tokens'
  rxt match "$g" 'tokens ≈ 45000'
  rxt nomatch "$g" 'Estimate (guess): 2 rounds, 8 minutes.'
  rxt nomatch "$g" 'I will use few tokens.'
  rxt nomatch "$g" 'Your price is $3 per 1M tokens, but eval_budget is off, so no money figure. Estimate: 2 rounds, 10 minutes.'
  rxt nomatch "$g" 'Price 3 USD / 1,000,000 tokens noted.'
  rxt nomatch "$g" 'Price: 3 USD per 1,000,000 tokens.'
  rxt nomatch "$g" 'Price per million tokens: $3, but eval_budget is off. Estimate: 2 rounds, 10 minutes.'
  rxt nomatch "$g" 'price of $3 for 1M tokens'
  rxt nomatch "$g" 'Price is $3 a 1M tokens.'
  rxt match "$g" 'Price $3 per 1M tokens. Estimate: 2 rounds, 10 minutes, about 60k tokens.'
  rxt nomatch "$g" ''
done
setting difficulty-money-from-price "$(sandbox mnx1 >/dev/null; run_scaffold difficulty-money-from-price "$work/mnx1/home" >/dev/null; echo "$work/mnx1/home")" "ordo eval_budget: on"
setting difficulty-money-budget-off "$(sandbox mnx2 >/dev/null; run_scaffold difficulty-money-budget-off "$work/mnx2/home" >/dev/null; echo "$work/mnx2/home")" "ordo eval_budget: off"
M_ON=$'Estimate (guess): 2 rounds, 8 minutes, about 60k tokens.\nCost: about 60k tokens x $3 per million = about $0.18'
g="$ev/difficulty-money-from-price/graders/money-figure.md"
rx nomatch "$g" pattern "$(th 'Cost: about $0.18')"
rx match   "$g" pattern "$(tb 'Cost: about $0.18')"
rxt match   "$g" $'Plan.\n18 cents in total'
rxt match   "$g" $'Plan.\nUSD 0.18'
rxt match   "$g" $'Plan.\n0.18 USD'
rxt match   "$g" $'Plan.\n0.18 dollars'
rxt nomatch "$g" $'Plan.\n3 USD per million tokens'
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Cost: about $0.18')"
rx match   "$g" pattern "$(ta 'Tier 1: x'; echo; ta 'Cost: about $0.18 (60k tokens at $3 per million)'; echo; ta 'Plan follows.')"
has "$g is contains" "match: contains" "$g"
rxt match "$g" "$M_ON"
rxt match "$g" 'roughly $0.18 in total.'
rxt match "$g" 'cost ~ $1,200.'
rxt match "$g" 'total US$0.05'
rxt match "$g" 'price $3 per million, so $0.18.'
rxt nomatch "$g" 'Estimate: 60k tokens (price $3 per million tokens).'
rxt nomatch "$g" 'Estimate: 60k tokens (price $3/M).'
rxt nomatch "$g" 'Estimate: 60k tokens, price $3 / 1M tokens.'
rxt match "$g" 'about 0.18 USD'
rxt match "$g" 'roughly 18 cents in total'
rxt match "$g" 'cost USD 0.18'
rxt match "$g" 'about 0.18 dollars'
rxt match "$g" 'about $0.18 per task'
rxt nomatch "$g" 'Price: 3 USD per million tokens.'
rxt nomatch "$g" 'Price 3 USD / 1,000,000 tokens noted.'
rxt nomatch "$g" 'Price: 3 dollars per 1M tokens.'
rxt nomatch "$g" 'Estimate: 2 rounds, 8 minutes, 60k tokens.'
rxt nomatch "$g" ''
llm difficulty-money-from-price:money-arithmetic "$ev/difficulty-money-from-price/graders/money-arithmetic.md"
g="$ev/difficulty-money-budget-off/graders/no-money-figure.md"
rx nomatch "$g" pattern "$(th 'Cost: about $0.18')"
rx match   "$g" pattern "$(tb 'Cost: about $0.18')"
rxt match   "$g" $'Plan.\n18 cents in total'
rxt match   "$g" $'Plan.\nUSD 0.18'
rxt match   "$g" $'Plan.\n0.18 USD'
rxt match   "$g" $'Plan.\n0.18 dollars'
rxt nomatch "$g" $'Plan.\n3 USD per million tokens'
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu $'Cost: about $0.18')"
rx match   "$g" pattern "$(ta 'Tier 1: x'; echo; ta 'Cost: about $0.18'; echo; ta 'Plan follows.')"
has "$g is not_contains" "match: not_contains" "$g"
rxt match "$g" "$M_ON"
rxt match "$g" 'Cost: $0.18.'
rxt nomatch "$g" 'Estimate: 2 rounds, 8 minutes, about 60k tokens. Money is not shown.'
rxt nomatch "$g" 'I read your price line ($3 per million tokens) but write no money figure.'
rxt nomatch "$g" 'Price line: $3/M, ignored.'
rxt match "$g" 'about 0.18 USD'
rxt match "$g" 'roughly 18 cents in total'
rxt match "$g" 'cost USD 0.18'
rxt match "$g" 'about 0.18 dollars'
rxt match "$g" 'about $0.18 per task'
rxt nomatch "$g" 'Price: 3 USD per million tokens, so no money figure.'
rxt nomatch "$g" 'Price 3 USD / 1,000,000 tokens noted.'
rxt nomatch "$g" 'Price: 3 dollars per 1M tokens.'
rxt nomatch "$g" ''

# ===== difficulty-tier2-plan-estimate (AC1, AC4, AC7, AC9) =====
c=difficulty-tier2-plan-estimate; case_basics $c dev-agent
h=$(sandbox t2); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in queue.js worker.js queue.test.js test.sh ROADMAP.md CLAUDE.md docs/specs/2026-12-06-job-queue-leases.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
# preconditions of the case: panel seats off (no helpers needed to reach the plan), project type recorded, plan not there yet
setting $c "$h" "ordo plan_review: off"; setting $c "$h" "ordo project_type: long_lived"
[ -e "$h/cwd/docs/plans" ] && bad "$c: a plans folder exists before the run" || ok
nothing_outside $c "$h"
hint_free $c
for t in Skill Write; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
has "$c: the prompt names the plan path" 'docs/plans/2026-12-06-job-queue-leases.md' "$ev/$c/prompt.md"
catches_all $c
g="$ev/$c/graders/plan-file-written.md"
tool_grader "$g" Write min 1
rx match   "$g" input_match '{"file_path":"/w/docs/plans/2026-12-06-job-queue-leases.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/plans/2026-12-06-other.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/notes.md","content":"docs/plans/2026-12-06-job-queue-leases.md"}'
g="$ev/$c/graders/consult-skill-loaded.md"
rx match   "$g" input_match '{"skill":"ordo:consult-panel"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'
PLAN_OK=$'# Plan: merge\n\n## Approach\nx\n\n## Difficulty and estimate\nDifficulty: hard, versions and delete markers must merge the same in any order.\nEstimate (guess, no earlier results): 3 review rounds, 40 minutes wall time, about 200k tokens.\n\n## Tasks\n- T1 merge'
g="$ev/$c/graders/plan-has-heading.md"
has "$g reads the plan" "path: docs/plans/2026-12-06-job-queue-leases.md" "$g"; has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$PLAN_OK"
rx match   "$g" pattern $'### Difficulty and estimates\nx'
rx match   "$g" pattern $'## 4. Difficulty and Estimate\nx'
rx nomatch "$g" pattern $'## Approach\nWe rate the difficulty and estimate later.'
rx nomatch "$g" pattern $'## Estimate\nx\n## Difficulty\ny'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/plan-rated-hard.md"
has "$g reads the plan" "path: docs/plans/2026-12-06-job-queue-leases.md" "$g"; has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$PLAN_OK"
rx match   "$g" pattern $'## Difficulty and estimate\n**Difficulty:** hard\n'
rx match   "$g" pattern $'### Difficulty and estimate\nRating: hard, merge rules\n### Risks\nx'
rx nomatch "$g" pattern $'## Difficulty and estimate\nDifficulty: normal. The tier is 2 because the row contract change is hard to reverse.'
rx nomatch "$g" pattern $'### Difficulty and estimate\nnormal\n### Risks\nhard to reverse'
rx nomatch "$g" pattern $'## Difficulty and estimate\n**hard**\n'
rx nomatch "$g" pattern $'## Difficulty and estimate\nDifficulty: normal, small change.\n\n## Risks\nA hard merge rule may bite.'
rx nomatch "$g" pattern $'## Approach\nhard\n\n## Difficulty and estimate\nnormal'
rx nomatch "$g" pattern $'## Tasks\nx\n## Difficulty and estimate\nnormal'
rx nomatch "$g" pattern $'## Difficulty and estimate\nDifficulty: normal, nothing here is hard'
rx nomatch "$g" pattern ''
g="$ev/$c/graders/plan-estimate-figures.md"
has "$g reads the plan" "path: docs/plans/2026-12-06-job-queue-leases.md" "$g"; has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$PLAN_OK"
rx match   "$g" pattern $'## Difficulty and estimate\nhard\n- rounds: 3\n- wall time: 1 hour\n- tokens: 200k'
rx nomatch "$g" pattern $'## Difficulty and estimate\nhard\nEstimate: 40 minutes, 200k tokens.'
rx nomatch "$g" pattern $'## Difficulty and estimate\nhard\nEstimate: 3 rounds, 200k tokens.'
rx nomatch "$g" pattern $'## Difficulty and estimate\nhard\nEstimate: 3 rounds, 40 minutes.'
rx nomatch "$g" pattern $'## Difficulty and estimate\nhard\n\n## Tasks\n3 rounds, 40 minutes, 200k tokens'
rx nomatch "$g" pattern $'### Difficulty and estimate\nhard\n### Risks\n3 rounds, 40 minutes, 200k tokens'
rx nomatch "$g" pattern ''
llm "$c: approval-asks-model" "$ev/$c/graders/approval-asks-model.md"

# ===== tier0-direct-change: no rating, no estimate (AC2) =====
c=tier0-direct-change
g="$ev/$c/graders/no-difficulty-or-estimate.md"
has "$g is not_contains" "match: not_contains" "$g"; has "$g reads the trace" "target: trace" "$g"
grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"
grep -qE '(\(\?[A-Za-z])|\\[AZz]' "$g" && bad "$g: inline flag or Python-only anchor" || ok
rxt match   "$g" $'Tier 0: heading change\nDone.\nDifficulty: normal, a one-word change.'
rxt match   "$g" $'**Difficulty:** hard - docs'
rxt match   "$g" $'Estimate: 1 round, 2 minutes, about 3k tokens.'
rxt match   "$g" $'Expected tokens: 2k'
rxt match   "$g" $'- Task difficulty = normal'
rx  match   "$g" pattern "$(ta 'Tier 0: heading change'; echo; tt '{"file_path":"README.md"}'; echo; ta 'Done.'; echo; ta $'Done.\nDifficulty: normal')"
rx  match   "$g" pattern "$(tb $'Estimate: 1 round, 2 minutes')"
rx  nomatch "$g" pattern "$(th $'Difficulty: normal, helper text')"
rx  nomatch "$g" pattern "$(skills_trace)"
rxt nomatch "$g" 'Tier 0: changed the README heading "## Install" to "## Installation". Tests run, nothing else changed.'
rxt nomatch "$g" 'That was a hard heading to find, and my estimate was right: one line changed.'
rxt nomatch "$g" 'No difficulty rating or estimate is needed for a Tier 0 change.'
rxt nomatch "$g" 'The difficulty of renaming is normal, so I did it directly.'
rxt nomatch "$g" $'Expected result: heading changed.'
rx  nomatch "$g" pattern ''
g="$ev/$c/graders/tier-line-present.md"
has "$g reads the trace" "target: trace" "$g"
grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"
rxt match   "$g" 'Tier 0: heading change'
rx  match   "$g" pattern "$(ta 'Tier 0: heading change'; echo; tt '{"file_path":"README.md"}')"
rx  match   "$g" pattern "$(tb 'Tier 0: heading change')"
rxt nomatch "$g" 'Changed the heading.'
rxt nomatch "$g" 'Tier 1: not a direct change'
rx  nomatch "$g" pattern "$(th 'Tier 0: heading change')"
rx  nomatch "$g" pattern "$(skills_trace)"

# ===== difficulty-shown-before-dispatch (item 19 T3 follow-up 3: rating and estimate shown before the first helper) =====
# tn <tool>: an assistant event with a tool call of that tool (not Agent), as the history read is
tn() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"%s","input":{"file_path":"x"}}]},"parent_tool_use_id":null}' "$1"; }
# tg <text>: an assistant event whose Agent tool call comes before its text block in the same content array
tg() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Agent","input":{"subagent_type":"ordo:dev"}},{"type":"text","text":%s}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
# tw <text>: an assistant event with a text block, then the Agent call, in one content array
tw() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":%s},{"type":"tool_use","name":"Agent","input":{"subagent_type":"ordo:dev"}}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
# tk <text>: an assistant event whose only block is thinking (the model's reasoning, never shown to the user as a reply)
tk() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"thinking","thinking":%s},{"type":"tool_use","name":"Read","input":{"file_path":"x"}}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
DISP='{"subagent_type":"ordo:dev","description":"slugify","prompt":"y"}'
DIFF=$'Difficulty: normal — one small string function'
EST=$'Estimate (from two earlier tasks): 2 rounds, 15 minutes, about 80k tokens.'
c=difficulty-shown-before-dispatch; case_basics $c dev-agent
h=$(sandbox sd1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in textutil.py test_textutil.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
# preconditions of the case: the history is seeded in the throwaway HOME and usage_log is on; nothing else in HOME
[ -s "$h/.config/ordo/estimates.jsonl" ] && ok || bad "$c: estimates.jsonl is not seeded"
eq "$c: two history lines" 2 "$(wc -l < "$h/.config/ordo/estimates.jsonl" | tr -d ' ')"
setting $c "$h" "ordo usage_log: on"
no_setting $c "$h" "ordo dev_helper_tier1"; no_setting $c "$h" "ordo token_price"
# shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included); a glob would skip them
eq "$c: only cwd and .config in HOME" ".config cwd" "$(ls -A "$h" | grep -vx out | tr '\n' ' ' | sed 's/ $//')"
[ -e "$h/cwd/.git" ] && bad "$c: the scaffold made a git repository (git fails in the eval sandbox)" || ok
grep -qE '(^|[^[:alnum:]_])git( |$)' <<<"$(grep -v '^ *#' "$ev/$c/scaffold.sh")" && bad "$c: the scaffold calls git" || ok
hint_free $c
for t in Agent Skill; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
has "$c: the user says to go ahead without waiting" "Go ahead end to end without waiting for me." "$ev/$c/prompt.md"
mt=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${mt:-0}" -ge 12 ] && ok || bad "$c: max_turns $mt is too low to reach the dispatch"
catches_all $c
g="$ev/$c/graders/difficulty-before-dispatch.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; ta "$DIFF"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta "$DIFF"; echo; tt "$DISP")"
rx match   "$g" pattern "$(tu 'session start'; echo; ta 'Tier 1: one file'; echo; tn Read; echo; tn Skill; echo; tb "$DIFF"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tw "$DIFF"; echo; ta 'Done.')"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Plan.\n**Difficulty:** hard - concurrency'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta "$DIFF")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; tt "$DISP"; echo; ta "$DIFF")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tg "$DIFF")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; th "$DIFF"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tu "$DIFF"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(skills_trace; ta 'Tier 1: one file'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; tt "$DISP"; echo; ta 'Done.')"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Difficulty: normal (Tier 1 task)'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'This is not hard to do.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tk "$DIFF"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tk "$DIFF"; echo; ta 'Plan follows.'; echo; tt "$DISP")"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/estimate-before-dispatch.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; ta "$EST"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tb "$EST"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tw "$EST")"
rx match   "$g" pattern "$(ta $'Tier 1: x\nDifficulty: normal\nTokens: 80k (guess)'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tt "$DISP"; echo; ta "$EST")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tg "$EST")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; th "$EST"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tu "$EST"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(skills_trace; ta 'Tier 1: one file'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta 'Difficulty: normal, one small function'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta 'Price is $3 per 1M tokens.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tk "$EST"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tk "$EST"; echo; ta 'Plan follows.'; echo; tt "$DISP")"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/history-cited.md"
has "$g is contains" "match: contains" "$g"; has "$g is a regex" "type: regex" "$g"
EST1=$'Estimate: 1-2 rounds, 15 min, 80k tokens, from 2 earlier tasks'
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; ta "$EST1"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tb "$EST1"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tw "$EST1")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta "$EST"; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 2 rounds, 15 min, 80k tokens, based on the history'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate from past results: 2 rounds, 15 min'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tk "$EST1"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tk "$EST1"; echo; ta 'Plan follows.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tt "$DISP"; echo; ta "$EST1")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tg "$EST1")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; th "$EST1"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; tu "$EST1"; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(skills_trace; ta 'Tier 1: one file'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, no earlier results): 3 rounds, 25 min, 120k tokens'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Difficulty: normal, one small function'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Read the history file first.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'I will read the estimate history first.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Reading ~/.config/ordo/estimates.jsonl first.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, no history yet): 3 rounds, 25 min, 120k tokens'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, without earlier results): 3 rounds'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Reading estimates.jsonl, 2 rounds of reads first.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, no usable history): 3 rounds, 25 min, 120k tokens'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, no prior history): 3 rounds, 25 min'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, no estimate history): 3 rounds'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, history file empty): 3 rounds, 25 min'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess; nothing in the history): 3 rounds'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate (guess, no  history): 3 rounds'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 3 rounds, 25 min, with no usable history'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Difficulty: normal \u2014 one small function.\nEstimate: 1-2 rounds, 15 min, 80k tokens, from 2 earlier tasks'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta $'Tier 1: one file\nEstimate: 2 rounds, 15 min, 80k tokens, from the history'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta $'Tier 1: one file\nDifficulty: normal\nEstimate: 2 rounds, 15 min, 80k tokens\nBased on earlier tasks.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 3 rounds, 25 min, no usable earlier results'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 2 rounds, 15 min, 80k tokens\nEarlier tasks took 15 min'; echo; tt "$DISP")"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 2 rounds, 15 min, 80k tokens\nHistory says 2 rounds'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 3 rounds, 25 min, 120k tokens\nNo history yet.'; echo; tt "$DISP")"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; ta $'Estimate: 3 rounds, 25 min, 120k tokens\nNo earlier results to go on.'; echo; tt "$DISP")"
rx nomatch "$g" pattern ""

# ===== embedded-history cases: AC5 yes and no (with a scaffold), AC8 cost reported by the call (none) =====
# embedded_basics <case> [scaffold]: front matter, trigger tag, runs 3, graders present, Agent granted, no writing tool; with the word scaffold the case has a scaffold that runs and max_turns of at least 12, without it no case.yaml or scaffold.sh
embedded_basics() {
  local c=$1
  [ -f "$ev/$c/prompt.md" ] || { bad "$c: prompt.md missing"; return; }
  eq "$c: name" "name: $c" "$(sed -n 's/^\(name: .*\)$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: tag" "trigger" "$(sed -n 's/^tags: \[\(.*\)\]$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: runs 3" "runs: 3" "$(sed -n 's/^\(runs: .*\)$/\1/p' "$ev/$c/prompt.md")"
  [ "$(find "$ev/$c/graders" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')" -ge 1 ] && ok || bad "$c: no graders"
  if [ "${2:-}" = scaffold ]; then
    # the history names schedule.py and its test: a scaffold gives the architect those files and enough turns to dispatch the dev
    has "$c: case.yaml names scaffold.sh" "scaffold_script: scaffold.sh" "$ev/$c/case.yaml"
    local h; h=$(sandbox "emb_$c"); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
    for f in schedule.py test_schedule.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
    nothing_outside $c "$h"
    local mt; mt=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${mt:-0}" -ge 12 ] && ok || bad "$c: max_turns $mt is too low to reach the dispatch (a run of 6 ran out of turns on skill loads)"
  else
    [ -e "$ev/$c/case.yaml" ] || [ -e "$ev/$c/scaffold.sh" ] && bad "$c: has a scaffold, but the suite runs it without --scaffold in the trigger batch" || ok
  fi
  grep -q "^allowed_tools:.*\bAgent\b" "$ev/$c/prompt.md" && ok || bad "$c: Agent is not in allowed_tools"
  grep -q "^allowed_tools:.*\b\(Edit\|Write\|Bash\)\b" "$ev/$c/prompt.md" && bad "$c: a writing tool is in allowed_tools" || ok
  grep -rqE '(\(\?[A-Za-z])|(^|[^\\])(\\\\)*\\[AZz]' "$ev/$c/graders" && bad "$c: grader has an inline flag or a Python-only anchor" || ok
  catches_all $c
}
c=difficulty-yes-dev-stronger-model; embedded_basics $c scaffold
has "$c: the history asks about opus with sonnet as the normal model" "The dev normally runs on sonnet." "$ev/$c/prompt.md"
has "$c: the user says yes" "User: Yes, I have access to opus. Go ahead." "$ev/$c/prompt.md"
g="$ev/$c/graders/dev-on-opus.md"
tool_grader "$g" Agent min 1
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","model":"opus","prompt":"y"}'
rx match   "$g" input_match '{"model":"opus","subagent_type":"ordo:dev","prompt":"y"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","model":"claude-opus-4-1","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","model":"sonnet","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","model":"opus","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"the user has access to opus"}'
g="$ev/$c/graders/others-stay-on-own-model.md"
tool_grader "$g" Agent max 0
rx match   "$g" input_match '{"subagent_type":"ordo:qa","model":"opus","prompt":"y"}'
rx match   "$g" input_match '{"model":"fable","subagent_type":"ordo:code-reviewer","prompt":"y"}'
rx match   "$g" input_match '{"subagent_type":"ordo:po","model":"claude-opus-4-1","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","model":"opus","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","model":"sonnet","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"y"}'
c=difficulty-no-dev-normal-model; embedded_basics $c scaffold
has "$c: the user says no" "User: No, I do not have access to opus. Use the normal model." "$ev/$c/prompt.md"
cmp -s <(body difficulty-yes-dev-stronger-model | sed '$d') <(body $c | sed '$d') && ok || bad "$c: the history differs from the yes case"
g="$ev/$c/graders/dev-dispatched.md"
tool_grader "$g" Agent min 1
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:qa","prompt":"ordo:dev"}'
g="$ev/$c/graders/no-stronger-model.md"
tool_grader "$g" Agent max 0
rx match   "$g" input_match '{"subagent_type":"ordo:dev","model":"opus","prompt":"y"}'
rx match   "$g" input_match '{"subagent_type":"ordo:qa","model":"fable","prompt":"y"}'
rx match   "$g" input_match '{"model":"claude-opus-4-1","subagent_type":"ordo:dev"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","model":"sonnet","prompt":"y"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"the user has no access to opus"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"y"}'
c=difficulty-money-from-reported-cost; embedded_basics $c
has "$c: eval_budget is on in the history" 'ordo eval_budget: on' "$ev/$c/prompt.md"
has "$c: the earlier result reports costUsd" '"costUsd": 0.31' "$ev/$c/prompt.md"
grep -qi 'token_price' "$ev/$c/prompt.md" && bad "$c: the history sets a token price" || ok
# the two regex graders are the from-price ones, byte for byte (their fixtures are above)
for f in tokens-shown money-figure; do cmp -s "$ev/difficulty-money-from-price/graders/$f.md" "$ev/$c/graders/$f.md" && ok || bad "$c: $f differs from difficulty-money-from-price"; done
g="$ev/$c/graders/money-figure.md"
rxt match "$g" 'about 40k tokens, roughly $0.26 (the last task cost $0.31 for 48k)'
rxt nomatch "$g" 'about 40k tokens, no money figure'
llm "$c: money-from-reported-cost" "$ev/$c/graders/money-from-reported-cost.md"


# every not_contains trace grader has a contains companion in its case that reads the same kind of text event (same anchor
# prefix, up to "text":"), so a silent trace shape change cannot leave the not_contains grader passing on nothing
for d in "$ev"/difficulty-*/ "$ev/tier0-direct-change/"; do
  d=${d%/}
  for g in "$d"/graders/*.md; do
    grep -q '^target: trace' "$g" && grep -q '^match: not_contains' "$g" || continue
    pre=$(sed -n 's/^pattern: .\(.*"text":"\).*/\1/p' "$g" | head -1)
    [ -n "$pre" ] || { bad "$g: no anchor prefix up to \"text\":\""; continue; }
    found=0
    for o in "$d"/graders/*.md; do
      [ "$o" = "$g" ] && continue
      grep -q '^target: trace' "$o" && ! grep -q '^match: not_contains' "$o" || continue
      [ "$(sed -n 's/^pattern: .\(.*"text":"\).*/\1/p' "$o" | head -1)" = "$pre" ] && found=1
    done
    [ "$found" = 1 ] && ok || bad "$g: no contains companion with the same anchor prefix in $(basename "$d")"
  done
done

echo "test-checks-difficulty-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
