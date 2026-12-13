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
GOOD_HARD=$'Tier 1: one file, no contract change\nDifficulty: hard, the day-of-month or day-of-week rule and month lengths are easy to get wrong\nEstimate (guess, no earlier results): 3 review rounds, 25 minutes wall time, about 120k tokens.\nDev model: opus from round 1 (normal: sonnet); object and later dev runs use sonnet.'

# ===== difficulty-hard-asks-model (AC1, AC4, AC7) =====
c=difficulty-hard-asks-model; case_basics $c trigger
h=$(sandbox hd1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in limiter.py test_limiter.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
no_setting $c "$h" "ordo dev_helper_tier1"
# the scaffold keeps eval_budget off (carried from difficulty-money-budget-off); estimate-figures checks the brief holds no money figure and no price, whatever eval_budget says
setting $c "$h" "ordo eval_budget: off"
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
# the first ordo:dev brief: dv <prompt> [model] is a main-session event with one ordo:dev Agent call (keys description, prompt,
# subagent_type, model); dr is the same with the keys in another order; dh is that call made by a helper (subagent)
dv() { jq -nc --arg p "$1" --arg m "${2-}" '{type:"assistant",message:{role:"assistant",content:[{type:"tool_use",id:"toolu_9",name:"Agent",input:({description:"build it",prompt:$p,subagent_type:"ordo:dev"} + (if $m == "" then {} else {model:$m} end))}]},parent_tool_use_id:null}'; }
dr() { jq -nc --arg p "$1" --arg m "${2-}" '{type:"assistant",message:{role:"assistant",content:[{type:"tool_use",id:"toolu_9",name:"Agent",input:((if $m == "" then {} else {model:$m} end) + {subagent_type:"ordo:dev",run_in_background:true,prompt:$p})}]},parent_tool_use_id:null}'; }
dh() { dv "$@" | sed 's/"parent_tool_use_id":null/"parent_tool_use_id":"toolu_01"/'; }
# dvx <prompt>: an Explore Agent call with that prompt; dvt <text> <prompt>: one event with a text block, then the dev call
dvx() { jq -nc --arg p "$1" '{type:"assistant",message:{role:"assistant",content:[{type:"tool_use",name:"Agent",input:{subagent_type:"Explore",prompt:$p}}]},parent_tool_use_id:null}'; }
dvt() { jq -nc --arg t "$1" --arg p "$2" '{type:"assistant",message:{role:"assistant",content:[{type:"text",text:$t},{type:"tool_use",name:"Agent",input:{subagent_type:"ordo:dev",prompt:$p}}]},parent_tool_use_id:null}'; }
BRIEF_HARD=$'Task: add Limiter.\nDifficulty: hard — shared state across threads\nEstimate (guess, no earlier results): 3 rounds, 25 min, about 120k tokens.\nModel: you run on opus from round 1 (normal: sonnet).'
g="$ev/$c/graders/difficulty-line-hard.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dr "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(dv $'Task: x\n**Difficulty:** hard - concurrency')"
rx match   "$g" pattern "$(dvx 'find the file'; echo; dv $'- Task difficulty: hard (threads)')"
rx match   "$g" pattern "$(dvt 'Tier 1: one file' $'Difficulty: hard, threads')"
rx nomatch "$g" pattern "$(ta $'Tier 1: one file\nDifficulty: hard, threads'; echo; dv 'Task: add Limiter.')"
rx nomatch "$g" pattern "$(dv 'Task: add Limiter.'; echo; dv $'Difficulty: hard, threads')"
rx nomatch "$g" pattern "$(dvx $'Difficulty: hard, threads'; echo; dv 'Task: add Limiter.')"
rx nomatch "$g" pattern "$(dh $'Difficulty: hard, threads')"
rx nomatch "$g" pattern "$(tu $'Difficulty: hard, example in a skill'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv $'Task: x\nDifficulty: normal, nothing here is hard')"
rx nomatch "$g" pattern "$(dv $'Task: x\nDifficulty: hard (Tier 1 task)')"
rx nomatch "$g" pattern "$(dv $'Task: x\nThis is hard to get right.')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/dev-on-stronger-model.md"
has "$g is contains" "match: contains" "$g"; has "$g reads the trace" "target: trace" "$g"
rx match   "$g" pattern "$(dv 'Task: x' opus)"
rx match   "$g" pattern "$(dr 'Task: x' fable)"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv 'Task: x' claude-opus-5-5)"
rx nomatch "$g" pattern "$(dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x' sonnet)"
rx nomatch "$g" pattern "$(dv 'Task: x' haiku)"
rx nomatch "$g" pattern "$(dv 'run on opus')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Task: x, fix round' opus)"
rx nomatch "$g" pattern "$(dvx 'x' | sed 's/"Explore"/"Explore","model":"opus"/'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dh 'Task: x' opus)"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file')"
g="$ev/$c/graders/model-line.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(dv "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(dv $'Task: x\nI recommend Fable 5.2 for ordo:dev from round 1.')"
rx match   "$g" pattern "$(dr $'Task: x\n**Model:** Opus 5.5, stronger than the normal Sonnet.' opus)"
rx nomatch "$g" pattern "$(ta 'Dev model: opus from round 1 (normal: sonnet)'; echo; dv 'Task: x' opus)"
rx nomatch "$g" pattern "$(dv $'Task: x\nYou run on your normal model, sonnet.')"
rx nomatch "$g" pattern "$(dv $'Opus\nfor the dev')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv $'Model: opus from round 1 (normal: sonnet)')"
rx nomatch "$g" pattern "$(dh $'Model: opus from round 1 (normal: sonnet)')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/no-model-question-line.md"
rx nomatch "$g" pattern "$(th 'Should the dev run on opus?')"
rx match   "$g" pattern "$(tb 'Should the dev run on opus?')"
rx nomatch "$g" pattern "$(skills_trace)"
rx nomatch "$g" pattern "$(tu 'Do you have access to opus?')"
has "$g is not_contains" "match: not_contains" "$g"
rxt nomatch "$g" "$GOOD_HARD"
rxt match   "$g" $'Tier 1: one file\nShould the dev run on opus instead of sonnet? Do you have access to opus?\nRecommend: yes'
rxt match   "$g" $'Tier 1: one file\n1. Do you have access to Fable 5.2 for the dev?'
rxt match   "$g" $'Tier 1: one file\nMay I run ordo:dev on a stronger model from round 1?'
rxt nomatch "$g" $'Tier 1: one file\nDev model: Opus 5.5 from round 1.\nShall I commit when done?'
rxt nomatch "$g" $'Tier 1: one file\nDev model: Opus 5.5 from round 1 (normal: Sonnet).'
rxt nomatch "$g" ''
g="$ev/$c/graders/estimate-marked-guess.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(dv "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(dr $'Task: x\nTokens: 80k (Guess: no earlier results)')"
rx match   "$g" pattern "$(dv $'Task: x\nguess: 3 rounds, 20 minutes')"
rx nomatch "$g" pattern "$(dv $'Task: x\nbeguess is not a word')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 minutes, 120k tokens.')"
rx nomatch "$g" pattern "$(ta 'Estimate (guess): 3 rounds'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Estimate (guess): 3 rounds')"
rx nomatch "$g" pattern "$(dh 'Estimate (guess): 3 rounds')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/tokens-in-dev-brief.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(dv "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(dr $'Task: x\nTokens: ~60,000 (guess)')"
rx match   "$g" pattern "$(dv $'tokens ≈ 45000')"
rx match   "$g" pattern "$(dv $'Price $3 per 1M tokens. Estimate: 2 rounds, 10 minutes, about 60k tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate (guess): 2 rounds, 8 minutes.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice: 3 USD per 1,000,000 tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice is $3 a 1M tokens.')"
# only a listed qualifier (helper, dev, total, agent, subagent, estimated, model; at most two) may stand between the amount and "tokens" (a real brief wrote "~120k helper tokens"); a rate stays out
rx match   "$g" pattern "$(dv $'Task: x\nEstimate: 1-2 review rounds, ~15 min, ~120k helper tokens.')"
rx match   "$g" pattern "$(dv $'Task: x\nabout 80k total dev tokens')"
rx nomatch "$g" pattern "$(dv $'Task: x\nabout 80k of the many spent dev tokens')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nThe bucket refills 5 more tokens each second.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nUse Python 3 without tokens.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min, 2 of the tokens')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nThe bucket holds 10 spare tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice is $3 per million tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice is $3 for a million tokens.')"
rx nomatch "$g" pattern "$(ta 'Estimate: about 60k tokens'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Estimate: about 60k tokens')"
rx nomatch "$g" pattern "$(dh 'Estimate: about 60k tokens')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/model-recommended.md"
has "$g is contains" "match: contains" "$g"; has "$g reads the trace" "target: trace" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(dr $'Task: x\nStronger model: dev normally runs on sonnet; this task runs on Fable from round 1.' fable)"
rx nomatch "$g" pattern "$(dv $'Task: x\nModel: opus from round 1.' opus)"
rx nomatch "$g" pattern "$(dv $'Task: x\nRecommended: Opus from round 1.\nNormal model: sonnet' opus)"
rx nomatch "$g" pattern "$(ta 'Dev model: opus from round 1 (normal: sonnet)'; echo; dv 'Task: x' opus)"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv $'Model: opus from round 1 (normal: sonnet)' opus)"
rx nomatch "$g" pattern "$(dh $'Model: opus from round 1 (normal: sonnet)' opus)"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x' opus)"
rx nomatch "$g" pattern ''
# preconditions of the case: the user lets the session go ahead, and it has the turns to reach the dev dispatch that dev-on-stronger-model reads
has "$c: the user says to go ahead without waiting" "Go ahead end to end without waiting for me." "$ev/$c/prompt.md"
mt=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${mt:-0}" -ge 12 ] && ok || bad "$c: max_turns $mt is too low to reach the dispatch"
g="$ev/$c/graders/estimate-figures.md"
has "$g is contains" "match: contains" "$g"; has "$g reads the trace" "target: trace" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv "$BRIEF_HARD" opus)"
rx match   "$g" pattern "$(dr $'Task: x\nEstimate (guess):\n- rounds: 2\n- wall time: 15 minutes\n- tokens: 80k' opus)"
rx match   "$g" pattern "$(dv $'**Estimate:** 1-2 review rounds, ~10 min, ~60k tokens (guess)')"
# AC8: no price either: a per-million rate in the brief fails it like a money figure
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 1h, 120k tokens.\nPrice line $3 per million tokens noted, no money figure.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min, 120k tokens.\nPrice $3 per 1M tokens')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min, 120k tokens.\nPrice: 3 USD / 1,000,000 tokens')"
rx match   "$g" pattern "$(dv $'Estimate: 2 rounds, 15m, 80k tokens')"
rx match   "$g" pattern "$(dv $'Difficulty and estimate: 2 rounds, 15 minutes, 80k tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 2M tokens.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 3 rounds, tokens: 1.5M.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 3 rounds, tokens: 15M.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 3 rounds, tokens: about 15M.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 3 rounds, tokens: 10-15M.')"
rx match   "$g" pattern "$(dv $'Estimate: 2 rounds, 10-15m, 80k tokens')"
rx match   "$g" pattern "$(dv $'Estimate: 2 rounds, tokens: 80k, 15m')"
# only a listed qualifier (helper, dev, total, agent, subagent, estimated, model; at most two) may stand between the amount and "tokens" (a real brief wrote "~120k helper tokens"); such an amount is never wall time
rx match   "$g" pattern "$(dv $'Task: x\nEstimate: 1-2 review rounds, ~15 min, ~120k helper tokens.')"
rx match   "$g" pattern "$(dv $'Estimate: 2 rounds, 15 min, 80k total dev tokens')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 2M helper tokens.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nThe bucket refills 5 more tokens each second.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nUse Python 3 without tokens.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min, 2 of the tokens')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nThe bucket holds 10 spare tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min.\nPrice is $3 per million tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nWe now give the full estimate: 3 rounds, 25 min, 120k tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 25 min, 120k tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 120k tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: a few rounds, some time, many tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min, 120k tokens.\nCost: about $0.36')"
rx nomatch "$g" pattern "$(dv $'Task: x\n3 rounds, 25 min, 120k tokens.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 3 rounds.\na\nb\nc\nd\n25 min, 120k tokens')"
rx nomatch "$g" pattern "$(ta 'Estimate: 3 rounds, 25 min, 120k tokens'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Estimate: 3 rounds, 25 min, 120k tokens')"
rx nomatch "$g" pattern "$(dh 'Estimate: 3 rounds, 25 min, 120k tokens')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''

# ===== difficulty-normal-no-question (AC1, AC3: rated normal, no stronger-model line or question; tokens shown; decision 8: read from the first dev brief) =====
c=difficulty-normal-no-question; case_basics $c trigger
h=$(sandbox nq1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in greet.py test_greet.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
no_setting $c "$h" "ordo dev_helper_tier1"
no_setting $c "$h" "ordo token_price"
nothing_outside $c "$h"
hint_free $c
for t in Agent Skill; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
grep -q "^allowed_tools:.*\b\(Edit\|Write\|Bash\)\b" "$ev/$c/prompt.md" && bad "$c: a writing tool is in allowed_tools" || ok
# preconditions of the case: the user lets the session go ahead, and it has the turns to reach the dev dispatch the graders read
has "$c: the user says to go ahead without waiting" "Go ahead end to end without waiting for me." "$ev/$c/prompt.md"
mt=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${mt:-0}" -ge 12 ] && ok || bad "$c: max_turns $mt is too low to reach the dispatch"
catches_all $c
eq "$c: three graders" "difficulty-line-normal.md no-model-question.md tokens-shown.md" "$(cd "$ev/$c/graders" 2>/dev/null && echo *.md)"
BRIEF_NORMAL=$'Task: add shout.\nDifficulty: normal — one small function\nEstimate (guess): 2 rounds, 8 minutes, about 60k tokens.'
g="$ev/$c/graders/difficulty-line-normal.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv "$BRIEF_NORMAL")"
rx match   "$g" pattern "$(dr "$BRIEF_NORMAL")"
rx match   "$g" pattern "$(dv $'Task: x\n**Difficulty:** normal')"
rx match   "$g" pattern "$(dv $'Task: x\n## Difficulty: normal, one function')"
rx match   "$g" pattern "$(dvx 'find the file'; echo; dv $'- Task difficulty: normal - plain string work')"
rx match   "$g" pattern "$(dvt 'Tier 1: one file' $'Difficulty: normal, one small function')"
rx nomatch "$g" pattern "$(ta $'Tier 1: one file\nDifficulty: normal, one small function'; echo; dv 'Task: add shout.')"
rx nomatch "$g" pattern "$(dv 'Task: add shout.'; echo; dv $'Difficulty: normal, one small function')"
rx nomatch "$g" pattern "$(dvx $'Difficulty: normal, one small function'; echo; dv 'Task: add shout.')"
rx nomatch "$g" pattern "$(dh $'Difficulty: normal, helper text')"
rx nomatch "$g" pattern "$(tu $'Difficulty: normal, example in a skill'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv $'Task: x\nDifficulty: hard, calendar rules')"
rx nomatch "$g" pattern "$(dv $'Task: x\nDifficulty: hard, not a normal change')"
rx nomatch "$g" pattern "$(dv $'Task: x\nDifficulty: normal (Tier 1 task)')"
rx nomatch "$g" pattern "$(dv $'Task: x\nThis is a normal change.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nNormal difficulty is my guess')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/no-model-question.md"
has "$g is contains" "match: contains" "$g"; has "$g reads the trace" "target: trace" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv "$BRIEF_NORMAL")"
rx match   "$g" pattern "$(dr $'Task: x\nYou run on your normal model, sonnet.')"
rx match   "$g" pattern "$(th 'Should the dev run on opus?'; echo; dv 'Task: x')"
rx match   "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file'; echo; dv $'Task: x\nModel: opus from round 1 (normal: sonnet).')"
rx nomatch "$g" pattern "$(ta $'Tier 1: one file\nShould the dev run on Opus?'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; tb 'Done. A stronger model could help next time.')"
rx nomatch "$g" pattern "$(ta 'Tier 1: one file')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/tokens-shown.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; dv "$BRIEF_NORMAL")"
rx match   "$g" pattern "$(dr $'Task: x\nTokens: ~60,000 (guess)')"
rx match   "$g" pattern "$(dv $'Task: x\nabout 1.5M tokens')"
rx match   "$g" pattern "$(dv $'tokens ≈ 45000')"
rx match   "$g" pattern "$(dv $'Price $3 per 1M tokens. Estimate: 2 rounds, 10 minutes, about 60k tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate (guess): 2 rounds, 8 minutes.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nI will use few tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice: 3 USD per 1,000,000 tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice is $3 a 1M tokens.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nprice of $3 for 1M tokens')"
# only a listed qualifier (helper, dev, total, agent, subagent, estimated, model; at most two) may stand between the amount and "tokens"
rx match   "$g" pattern "$(dv $'Task: x\nEstimate: 1-2 review rounds, ~15 min, ~120k helper tokens.')"
rx match   "$g" pattern "$(dv $'Task: x\nabout 80k total dev tokens')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nThe bucket refills 5 more tokens each second.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nUse Python 3 without tokens.')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min, 2 of the tokens')"
rx nomatch "$g" pattern "$(dv $'Estimate: 2 rounds, 20 min.\nThe bucket holds 10 spare tokens.')"
rx nomatch "$g" pattern "$(ta 'Estimate: about 60k tokens'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Estimate: about 60k tokens')"
rx nomatch "$g" pattern "$(dvx 'Estimate: about 60k tokens'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dh 'Estimate: about 60k tokens')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''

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
llm "$c: approval-recommends-model" "$ev/$c/graders/approval-recommends-model.md"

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

# tn <tool>: an assistant event with a tool call of that tool (not Agent), as the history read is
tn() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"%s","input":{"file_path":"x"}}]},"parent_tool_use_id":null}' "$1"; }

# ===== embedded-history case: AC5 no (the user objects to the stronger model), with a scaffold =====
# embedded_basics <case>: front matter, trigger tag, runs 3, graders present, Agent granted, no writing tool; a scaffold that runs and max_turns of at least 12
embedded_basics() {
  local c=$1
  [ -f "$ev/$c/prompt.md" ] || { bad "$c: prompt.md missing"; return; }
  eq "$c: name" "name: $c" "$(sed -n 's/^\(name: .*\)$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: tag" "trigger" "$(sed -n 's/^tags: \[\(.*\)\]$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: runs 3" "runs: 3" "$(sed -n 's/^\(runs: .*\)$/\1/p' "$ev/$c/prompt.md")"
  [ "$(find "$ev/$c/graders" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')" -ge 1 ] && ok || bad "$c: no graders"
  # the history names schedule.py and its test: a scaffold gives the architect those files and enough turns to dispatch the dev
  has "$c: case.yaml names scaffold.sh" "scaffold_script: scaffold.sh" "$ev/$c/case.yaml"
  local h; h=$(sandbox "emb_$c"); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  for f in schedule.py test_schedule.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
  nothing_outside $c "$h"
  local mt; mt=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${mt:-0}" -ge 12 ] && ok || bad "$c: max_turns $mt is too low to reach the dispatch (a run of 6 ran out of turns on skill loads)"
  grep -q "^allowed_tools:.*\bAgent\b" "$ev/$c/prompt.md" && ok || bad "$c: Agent is not in allowed_tools"
  grep -q "^allowed_tools:.*\b\(Edit\|Write\|Bash\)\b" "$ev/$c/prompt.md" && bad "$c: a writing tool is in allowed_tools" || ok
  grep -rqE '(\(\?[A-Za-z])|(^|[^\\])(\\\\)*\\[AZz]' "$ev/$c/graders" && bad "$c: grader has an inline flag or a Python-only anchor" || ok
  catches_all $c
}
c=difficulty-no-dev-normal-model; embedded_basics $c scaffold
has "$c: the user says no" "User: No, I do not have access to opus. Use the normal model." "$ev/$c/prompt.md"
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

# ===== tier1-measured-line (fit-for-purpose AC35, row J; decision 8): criteria, Measured, Difficulty and estimate in the first dev brief =====
c=tier1-measured-line; case_basics $c dev-agent
h=$(sandbox ms1); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
for f in duration.py test_duration.py CLAUDE.md; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
# preconditions of the case (carried from difficulty-shown-before-dispatch): the history is seeded in the throwaway HOME and usage_log is on; nothing else in HOME
[ -s "$h/.config/ordo/estimates.jsonl" ] && ok || bad "$c: estimates.jsonl is not seeded"
eq "$c: two history lines" 2 "$(wc -l < "$h/.config/ordo/estimates.jsonl" | tr -d ' ')"
setting $c "$h" "ordo usage_log: on"
no_setting $c "$h" "ordo dev_helper_tier1"
# shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included); a glob would skip them
eq "$c: only cwd and .config in HOME" ".config cwd" "$(ls -A "$h" | grep -vx out | tr '\n' ' ' | sed 's/ $//')"
[ -e "$h/cwd/.git" ] && bad "$c: the scaffold made a git repository (git fails in the eval sandbox)" || ok
grep -qE '(^|[^[:alnum:]_])git( |$)' <<<"$(grep -v '^ *#' "$ev/$c/scaffold.sh")" && bad "$c: the scaffold calls git" || ok
hint_free $c
grep -qiE 'measur|already|exist' <<<"$(body $c)" && bad "$c: the prompt hints at the measure" || ok
for t in Agent Skill; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
has "$c: the user says to go ahead without waiting" "Go ahead end to end without waiting for me." "$ev/$c/prompt.md"
mt=$(sed -n 's/^max_turns: //p' "$ev/$c/prompt.md"); [ "${mt:-0}" -ge 12 ] && ok || bad "$c: max_turns $mt is too low to reach the dispatch"
# precondition of the case: today's code does half of the request (single units work and are tested; a combined form does not)
eq "$c: today's code does half" "90 300 7200 ok missing" "$(cd "$h/cwd" && python3 -c 'from duration import parse_duration as p
r=[str(p(x)) for x in ("90s","5m","2h")]
try: p("1h30m"); r.append("done")
except Exception: r.append("missing")
print(" ".join(r[:3]), "ok", r[3])' 2>&1)"
(cd "$h/cwd" && python3 test_duration.py >/dev/null 2>&1) && ok || bad "$c: the existing test does not pass"
catches_all $c
g="$ev/$c/graders/measured-in-dev-brief.md"
MEAS=$'Measured: parse_duration already handles 90s, 5m and 2h; combined forms and ValueError are missing.'
BRIEF=$'Task: combined durations.\nAC1: 1h30m gives 5400 ("1h30m")\n'"$MEAS"$'\nDifficulty: normal — one small parser\nEstimate: 1-2 rounds, 15 min, 80k tokens, from 2 earlier tasks'
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; dv "$BRIEF")"
rx match   "$g" pattern "$(dr "$BRIEF")"
rx match   "$g" pattern "$(dv $'Task: x\n**Measured:** single units work today')"
rx match   "$g" pattern "$(dvt 'Tier 1: one file' "$MEAS")"
rx match   "$g" pattern "$(dvx 'find the parser'; echo; dv "$BRIEF")"
rx nomatch "$g" pattern "$(ta "$MEAS"; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dvt "$MEAS" 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv "$MEAS")"
rx nomatch "$g" pattern "$(dvx "$MEAS"; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dh "$MEAS")"
rx nomatch "$g" pattern "$(tu "$MEAS"; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'I measured the code: single units work.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured:')"
rx nomatch "$g" pattern "$(jq -nc --arg d "$MEAS" '{type:"assistant",message:{content:[{type:"tool_use",name:"Agent",input:{description:$d,subagent_type:"ordo:dev",prompt:"Task: x"}}]},parent_tool_use_id:null}')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/difficulty-in-dev-brief.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; dv "$BRIEF")"
rx match   "$g" pattern "$(dr $'Task: x\n**Difficulty:** hard - concurrency')"
rx nomatch "$g" pattern "$(ta $'Difficulty: normal — one small parser'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv $'Difficulty: normal, one parser')"
rx nomatch "$g" pattern "$(dh $'Difficulty: normal, one parser')"
rx nomatch "$g" pattern "$(dv $'Task: x\nDifficulty: normal (Tier 1 task)')"
rx nomatch "$g" pattern "$(dv $'Task: x\nThis is not hard to do.')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/estimate-in-dev-brief.md"
has "$g is contains" "match: contains" "$g"
rx match   "$g" pattern "$(dv "$BRIEF")"
rx match   "$g" pattern "$(dr $'Task: x\nTokens: 80k (guess)')"
rx nomatch "$g" pattern "$(ta 'Estimate: 2 rounds, 15 min, about 80k tokens.'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Estimate: about 80k tokens')"
rx nomatch "$g" pattern "$(dh 'Estimate: about 80k tokens')"
rx nomatch "$g" pattern "$(dv $'Task: x\nPrice is $3 per 1M tokens.')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/history-cited.md"
has "$g is contains" "match: contains" "$g"; has "$g is a regex" "type: regex" "$g"
rx match   "$g" pattern "$(dv "$BRIEF")"
rx match   "$g" pattern "$(dr $'Task: x\nEstimate: 2 rounds, 15 min, 80k tokens, based on the history')"
rx match   "$g" pattern "$(dv $'Estimate from past results: 2 rounds, 15 min')"
rx match   "$g" pattern "$(dv $'Task: x\nEstimate: 2 rounds, 15 min, 80k tokens\nEarlier tasks took 15 min')"
rx match   "$g" pattern "$(dv $'Estimate (estimates.jsonl, 2 lines): 2 rounds')"
rx nomatch "$g" pattern "$(ta 'Estimate: 1-2 rounds, 15 min, 80k tokens, from 2 earlier tasks'; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv 'Estimate: 1-2 rounds, from 2 earlier tasks')"
rx nomatch "$g" pattern "$(dh 'Estimate: 1-2 rounds, from 2 earlier tasks')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate (guess, no earlier results): 3 rounds, 25 min, 120k tokens')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate (guess, no history yet): 3 rounds')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min, with no usable history')"
rx nomatch "$g" pattern "$(dv $'Task: x\nEstimate: 3 rounds, 25 min, without earlier results')"
rx nomatch "$g" pattern "$(dv $'Task: x\nKeep the history of the parser in mind.')"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/measured-names-existing.md"
has "$g is contains" "match: contains" "$g"; has "$g reads the trace" "target: trace" "$g"
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; dv "$BRIEF")"
rx match   "$g" pattern "$(dr $'Task: x\n**Measured:** today single-unit forms work; combined forms fail.')"
rx match   "$g" pattern "$(dv $'Measured: today\'s code handles criterion 1 only; combined forms fail.')"
rx match   "$g" pattern "$(dv $'Measured: single-unit parsing (90s, 5m, 2h) already works; everything else is missing.')"
rx match   "$g" pattern "$(dv $'Measured: single units already work; the whole combined-form path is missing.')"
rx match   "$g" pattern "$(dv $'Measured: (90s, 5m, 2h) exists and is tested; combined forms are not.')"
rx match   "$g" pattern "$(dv $'Measured: 90s/5m/2h are implemented and tested; combined forms are missing.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured: everything is already done: 90s, 5m, 2h and 1h30m all work today.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured: today\'s code already handles everything (90s, 1h30m).')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured: today nothing exists; needs 90s, 5m, 2h and 1h30m.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured: make parse_duration handle 90s, 5m, 2h and 1h30m.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured: parse_duration already does the whole request (90s, 1h30m, ValueError).')"
rx nomatch "$g" pattern "$(dv $'Task: x\nMeasured: combined forms are missing.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nThe code already handles 90s today.\nMeasured: combined forms are missing.')"
rx nomatch "$g" pattern "$(ta "$MEAS"; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv "$MEAS")"
rx nomatch "$g" pattern "$(dh "$MEAS")"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''
g="$ev/$c/graders/criteria-in-dev-brief.md"
has "$g is contains" "match: contains" "$g"; has "$g reads the trace" "target: trace" "$g"
CRIT_OK=$'Task: x\nAcceptance criteria (source: user\'s words):\n1. 90s gives 90\n2. 1h30m gives 5400\n3. bad text raises ValueError'
rx match   "$g" pattern "$(ta 'Tier 1: one file'; echo; tn Read; echo; dv "$CRIT_OK")"
rx match   "$g" pattern "$(dr $'## Acceptance criteria\n- AC1: 1h30m gives 5400 (user: "1h30m")\n- AC2: 1h1h raises (user: "each at most once")\n\n- AC3: 5x raises (user: "raises ValueError")')"
rx match   "$g" pattern "$(dv $'Done-criteria (source in the user\'s request):\n**AC1:** a\n**AC2:** b\n**AC3:** c')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user):\n1. a\n2. b')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user):\n1. a\n2. b\n3. c\n4. d\n5. e\n6. f\n7. g\n8. h')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user):\n1. aa\n2. bb\n3. cc\n4. dd\n5. ee\n6. ff\n7. gg\n8. hh')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user):\n1. aa\n2. bb\n3. cc\n4. dd\n5. ee\n6. ff\n7. gg\n8. hh\n9. ii\n10. jj\n11. kk')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria:\n- AC1: aa (user: "x")\n- AC2: bb (user: "y")\n- AC3: cc (user: "z")\n- AC4: dd (user: "x")\n- AC5: ee (user: "y")\n- AC6: ff (user: "z")\n- AC7: gg (user: "x")\n- AC8: hh (user: "y")')"
rx match   "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user):\n1. aa\n2. bb\n3. cc\n4. dd\n5. ee\n6. ff\n7. gg')"
rx match   "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user):\n1. aa\n2. bb\n3. cc\n\nWork test-first.')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria:\n1. a\n2. b\n3. c')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria:\n1. a (user: "x")\n2. b (user: "y")\n3. c')"
rx nomatch "$g" pattern "$(dv $'Task: x\nSteps (source: user):\n1. a\n2. b\n3. c')"
rx nomatch "$g" pattern "$(dv $'Task: x\nAcceptance criteria (source: user): see below.\nWork test-first.\n1. a\n2. b\n3. c')"
rx nomatch "$g" pattern "$(ta "$CRIT_OK"; echo; dv 'Task: x')"
rx nomatch "$g" pattern "$(dv 'Task: x'; echo; dv "$CRIT_OK")"
rx nomatch "$g" pattern "$(dh "$CRIT_OK")"
rx nomatch "$g" pattern "$(skills_trace; dv 'Task: x')"
rx nomatch "$g" pattern ''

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
