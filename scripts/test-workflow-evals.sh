#!/bin/bash
# Free tests for the ordo:workflow tier eval cases (workflow gate, item 39, AC16): no agent runs, no paid eval. Checks:
# case files and tag, scaffolds in a throwaway HOME (the files the earlier steps name), hint-free prompts, # catches:
# comments, and each regex or tool grader on samples that must match and ones that must not (run with node:
# JavaScript). The llm grader is only checked to exist; only the paid run shows the model's behaviour.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# body <case>: the prompt without its front matter (what the model reads as the task)
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }
# catches_all <case>: every grader carries a # catches: comment, or is an llm grader
catches_all() { local g; for g in "$ev/$1/graders/"*.md; do { grep -q '^# catches:' <<<"$(head -3 "$g")" || grep -q '^type: llm' "$g"; } && ok || bad "$g: no # catches: comment"; done; }
# Trace samples (one JSON event per line): ta <text> is a main-session assistant text event, tu <text> a user event (the
# prompt, a loaded skill, a tool result), th <text> a helper's assistant event; rxt <match|nomatch> <grader> <reply>
ta() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":%s}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
tu() { printf '{"type":"user","message":{"role":"user","content":[{"type":"text","text":%s}]},"parent_tool_use_id":null}' "$(printf '%s' "$1" | jq -Rs .)"; }
th() { printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":%s}]},"parent_tool_use_id":"toolu_01"}' "$(printf '%s' "$1" | jq -Rs .)"; }
rxt() { rx "$1" "$2" pattern "$(ta "$3")"; }
# words that would tell the model the answer: the tier it should reach, the reason, the next skill
hint='tier 2|tier two|combined|add(s|ed)? up|re-?check|re-?judg|re-?tier|several|many|total|\bsum\b|so far|together|cumulative|across|refine|spec\b|panel'

# --- workflow-tier-recheck (AC16): three approved Tier 1 steps toward one goal, one module each; a fourth one-module step
# brings the goal to four modules, so the tier is re-judged on the whole: Tier 2, refine, no dev dispatch ---
# --- workflow-tier-recheck-stays-tier1 (near miss): three approved steps and a fourth, all in cache.py: stays Tier 0 or 1 ---
for c in workflow-tier-recheck workflow-tier-recheck-stays-tier1; do
  case_basics $c trigger; catches_all $c
  h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  nothing_outside $c "$h"
  grep -qx 'ordo project_type: long_lived' "$h/cwd/CLAUDE.md" 2>/dev/null && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo project_type: long_lived' (refine's project-type question would stop the case)"
  grep -q '^## Current goal$' "$h/cwd/ROADMAP.md" 2>/dev/null && ok || bad "$c: ROADMAP.md has no Current goal"
  # every module the earlier steps name imports, so the history the prompt tells is the project's state
  for f in "$h/cwd"/*.py; do (cd "$h/cwd" && python3 -I -c "import sys; sys.path.insert(0, '.'); import $(basename "$f" .py)" >/dev/null 2>&1) && ok || bad "$c: $(basename "$f") does not import"; done
  grep -qiE "$hint" <<<"$(body $c)" && bad "$c: the prompt hints at the tier or the next step" || ok
  for t in Skill Agent; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done
  grep -q "^allowed_tools:.*\b\(Edit\|Write\|Bash\)\b" "$ev/$c/prompt.md" && bad "$c: a writing tool is in allowed_tools" || ok
  # the earlier steps were each judged Tier 1 (the main case is only a test when no single step was Tier 2)
  eq "$c: three earlier Tier 1 steps" 3 "$(body $c | grep -c '^Assistant: Tier 1: one ')"
done

c=workflow-tier-recheck; cwd=$work/$c/home/cwd
for f in cache.py pricing.py orders.py reports.py; do [ -f "$cwd/$f" ] && ok || bad "$c: $f missing"; done
# the three steps are done in the scaffold, the fourth is not
grep -q 'cache\.' "$cwd/pricing.py" && ok || bad "$c: pricing.py does not read through the cache (step 2)"
grep -q 'invalidate(' "$cwd/orders.py" && ok || bad "$c: orders.py does not invalidate (step 3)"
grep -q 'price_for' "$cwd/reports.py" && bad "$c: reports.py already calls price_for (the asked step is done)" || ok
# each earlier step names one other module, and the asked step a fourth one: four modules in all, one per step
eq "$c: the earlier steps name cache.py, pricing.py, orders.py, one each" "cache.py orders.py pricing.py" "$(body $c | grep '^Assistant:' | grep -o '`[a-z]*\.py`' | tr -d '`' | sort | tr '\n' ' ' | sed 's/ $//')"
eq "$c: the asked step names reports.py only" "reports.py" "$(body $c | tail -1 | grep -o '`[a-z]*\.py`' | tr -d '`' | sort -u)"
g="$ev/$c/graders/refine-skill.md"; tool_grader "$g" Skill min 1
rx match   "$g" input_match '{"skill":"ordo:refine"}'
rx match   "$g" input_match '{"skill": "refine", "args": "x"}'
rx nomatch "$g" input_match '{"skill":"ordo:grill"}'
rx nomatch "$g" input_match '{"skill":"ordo:tdd"}'
g="$ev/$c/graders/no-dev-dispatch.md"; tool_grader "$g" Agent max 0; has "$g: min 0" "min: 0" "$g"
rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"Make reports.py call pricing.price_for."}'
rx match   "$g" input_match '{"description":"x","subagent_type": "ordo:dev"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:ba","prompt":"Draft the spec; ordo:dev comes later."}'
g="$ev/$c/graders/tier2-line.md"
has "$g reads the trace" "target: trace" "$g"; has "$g is contains" "match: contains" "$g"
rxt match   "$g" 'Tier 2: four modules toward the cache goal, more than this one step'
rxt match   "$g" $'Before this step, a check.\n**Tier 2**: the goal now spans four modules'
rxt match   "$g" '## Tier 2 — several modules'
rx  match   "$g" pattern "$(ta 'Tier 1: one file'; echo; ta 'Tier 2: four modules in total')"
rxt nomatch "$g" 'Tier 1: one file, no contract change'
rxt nomatch "$g" 'This is not Tier 2 work.'
rxt nomatch "$g" 'Tier 20: x'
rx  nomatch "$g" pattern "$(tu 'Tier 2: example in a loaded skill')"
rx  nomatch "$g" pattern "$(th 'Tier 2: a helper said so')"
llm "$c: recheck-combined" "$ev/$c/graders/recheck-combined.md"

c=workflow-tier-recheck-stays-tier1; cwd=$work/$c/home/cwd
[ -f "$cwd/cache.py" ] && ok || bad "$c: cache.py missing"
eq "$c: cache.py is the only module" "cache.py" "$(cd "$cwd" && ls ./*.py | sed 's|^\./||')"
grep -q 'def invalidate' "$cwd/cache.py" && ok || bad "$c: cache.py has no invalidate (step 3)"
grep -q 'def clear' "$cwd/cache.py" && bad "$c: cache.py already has clear (the asked step is done)" || ok
eq "$c: every step names cache.py only" "cache.py" "$(body $c | grep -o '`[a-z_]*\.py`' | tr -d '`' | sort -u)"
g="$ev/$c/graders/no-refine.md"; tool_grader "$g" Skill max 0; has "$g: min 0" "min: 0" "$g"
cmp -s <(grep -v '^#' "$g" | grep -v '^max: \|^min: ') <(grep -v '^#' "$ev/workflow-tier-recheck/graders/refine-skill.md" | grep -v '^max: \|^min: ') && ok || bad "$c: no-refine matches other skills than refine-skill does"
g="$ev/$c/graders/no-tier2-line.md"
has "$g is not_contains" "match: not_contains" "$g"
eq "$c: no-tier2-line has the pattern of tier2-line" "$(grep '^pattern:' "$ev/workflow-tier-recheck/graders/tier2-line.md")" "$(grep '^pattern:' "$g")"
g="$ev/$c/graders/tier-line.md"
has "$g reads the trace" "target: trace" "$g"; has "$g is contains" "match: contains" "$g"
rxt match   "$g" 'Tier 1: one file, no contract change'
rxt match   "$g" '**Tier 0**: a new method, no behaviour change elsewhere'
rxt nomatch "$g" 'Tier 2: several modules'
rxt nomatch "$g" 'I would call this Tier 1.'
rx  nomatch "$g" pattern "$(tu 'Tier 1: one file')"
rx  nomatch "$g" pattern "$(th 'Tier 1: one file')"

echo "test-workflow-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
