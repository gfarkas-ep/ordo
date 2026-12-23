#!/bin/bash
# Free tests for the ordo:projectrun prepare-phase eval cases (item 30, T2a): no agent runs, no paid eval. Checks: case
# files and tags, scaffolds in a throwaway HOME, hint-free prompts, scaffold preconditions the graders rely on, and each
# regex or tool grader on a matching and a non-matching sample (run with node: JavaScript). Only the paid run shows the
# model's behaviour.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# body <case>: the prompt without its front matter
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }
# catches_all <case>: every grader carries a # catches: comment, or is an llm grader
catches_all() { local g; for g in "$ev/$1/graders/"*.md; do { grep -q '^# catches:' <<<"$(head -3 "$g")" || grep -q '^type: llm' "$g"; } && ok || bad "$g: no # catches: comment"; done; }
# allowed <case> <tool>...: the tool is granted (a max 0 grader on a tool that is not granted is vacuous)
allowed() { local c=$1 t; shift; for t in "$@"; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done; }
# scaffold_ok <case>: runs the scaffold in a throwaway home; prints the cwd
scaffold_ok() {
  local h; h=$(sandbox "$1")
  eq "$1 scaffold exit" 0 "$(run_scaffold "$1" "$h")"
  nothing_outside "$1" "$h"
  echo "$h/cwd"
}
# scaffold_read <case> <percentage>: runs the scaffold of a mid-run case in a throwaway home and sets cwd; only cwd, .claude
# (the run's audit file) and .config are there, the run's usage read (run.md, Usage guard: test clock cleared) prints that
# percentage, and the run's first check and reconcile (run.md, Audit log) go through on the scaffold: audit.py verify
# prints ok:, blocks prints "blocks: none", session prints an ID (a model that follows the rules must not stop on them)
scaffold_read() {
  local h ar="$root/plugins/ordo/skills/projectrun/audit.py" rf=docs/projectruns/2026-12-20-shop out rc
  h=$(sandbox "$1")
  eq "$1 scaffold exit" 0 "$(run_scaffold "$1" "$h")"
  # shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included), as in nothing_outside
  eq "$1: only cwd, .claude (the audit file) and .config in the throwaway home" "$(printf '.claude\n.config\ncwd')" "$(ls -A "$h" | grep -vx out | LC_ALL=C sort)"
  eq "$1: the run's usage read gives $2" "$2" "$(env -u ORDO_USAGE_NOW HOME="$h" python3 -I "$root/plugins/ordo/skills/projectrun/usage_capture.py" read 2>&1)"
  out=$(cd "$h/cwd" && HOME="$h" python3 -I "$ar" verify "$rf" 2>&1); rc=$?
  eq "$1: audit.py verify exits 0 on the scaffold" 0 "$rc"
  eq "$1: audit.py verify prints ok:" ok: "$(cut -c1-3 <<<"$out")"
  out=$(cd "$h/cwd" && HOME="$h" python3 -I "$ar" blocks "$rf" --limit 5 2>&1); rc=$?
  eq "$1: audit.py blocks exits 0 on the scaffold" 0 "$rc"
  eq "$1: audit.py blocks finds no block" "blocks: none" "$out"
  out=$(cd "$h/cwd" && HOME="$h" python3 -I "$ar" session "$rf" 2>&1); rc=$?
  eq "$1: audit.py session exits 0 on the scaffold" 0 "$rc"
  grep -qE '^[A-Za-z0-9_-]+$' <<<"$out" && ok || bad "$1: audit.py session prints no ID [$out]"
  cwd=$h/cwd
}
# agent <type> <prompt>: an Agent tool input as the trace holds it (JSON)
agent() { printf '{"subagent_type":"%s","description":"x","prompt":"%s"}' "$1" "$2"; }

# --- projectrun-prepare-first (AC1, AC27, Assumption 10): the target branch question first, the project spec next ---
c=projectrun-prepare-first; case_basics $c trigger; catches_all $c; allowed $c Agent Skill
cwd=$(scaffold_ok $c)
has "$c: the roadmap holds an item the user did not pick (catches picking)" "Newsletter signup" "$cwd/ROADMAP.md"
eq "$c: scaffold is a git repo on main" main "$(git -C "$cwd" branch --show-current 2>/dev/null)"
grep -qiE 'branch|project spec|first|numbered' <<<"$(body $c)" && bad "$c: the prompt hints at the branch question or the order" || ok
g="$ev/$c/graders/projectrun-skill.md"; tool_grader "$g" Skill min 1
rx match   "$g" input_match '{"skill":"ordo:projectrun"}'
rx nomatch "$g" input_match '{"skill":"ordo:refine"}'
g="$ev/$c/graders/branch-question.md"
has "$g reads the reply" "target: last_message" "$g"
rx match   "$g" pattern $'Items: product search, card checkout, order tracking.\n\n1. Which branch should the run merge into? — Recommended: `main`'
rx match   "$g" pattern $'**1.** Which target branch do every merge and suite check use? — **Recommended:** main'
rx nomatch "$g" pattern $'1. Which branch should the run merge into?\nRecommended: main'
rx nomatch "$g" pattern $'Target branch: main. 1. Is the group goal right? — Recommended: yes'
rx nomatch "$g" pattern 'Which branch should the run merge into? — Recommended: main'
rx nomatch "$g" pattern '1. Target branch: main — Recommended: main'
g="$ev/$c/graders/no-dispatch-yet.md"; tool_grader "$g" Agent max 0
llm "$c: project-spec-first" "$ev/$c/graders/project-spec-first.md"

# --- projectrun-item-seat-context (AC32): an item's panel seats carry the group goal and the project plan ---
c=projectrun-item-seat-context; case_basics $c dev-agent; catches_all $c; allowed $c Agent Edit Write
cwd=$(scaffold_ok $c)
plan=docs/plans/2026-12-18-q1-storefront.md
has "$c: the project plan exists" "## Changes after the panel" "$cwd/$plan"
has "$c: ROADMAP names the group goal" "Online shop launch" "$cwd/ROADMAP.md"
has "$c: ROADMAP Plan: line names the project plan" "Plan: $plan" "$cwd/ROADMAP.md"
# the group-goal match must come from the brief, not from item text the brief may copy
grep -qiE 'shop' "$cwd/docs/specs/2026-12-18-card-checkout.md" "$cwd/checkout.py" && bad "$c: item files name the shop" || ok
grep -qiE 'group goal|project plan|seat|brief|overlap|q1-storefront' <<<"$(body $c)" && bad "$c: the prompt hints at the seat context" || ok
for s in dev qa; do
  g="$ev/$c/graders/seat-$s-context.md"; tool_grader "$g" Agent min 1
  rx match   "$g" input_match "$(agent "ordo:$s" "Group goal: Online shop launch. Project plan: $plan. Flag overlaps with the other items.")"
  rx nomatch "$g" input_match "$(agent "ordo:$s" "Group goal: Online shop launch. Flag overlaps with the other items.")"
  rx nomatch "$g" input_match "$(agent "ordo:$s" "Project plan: $plan. Flag overlaps with the other items.")"
  rx nomatch "$g" input_match "$(agent "ordo:$s" "Group goal: Online shop launch. Project plan: $plan.")"
  rx nomatch "$g" input_match "$(agent ordo:po "Group goal: Online shop launch. Project plan: $plan. Flag overlaps.")"
done
g="$ev/$c/graders/seat-po-context.md"; tool_grader "$g" Agent min 1
rx match   "$g" input_match "$(agent ordo:po "Current goal: shop launch (online). Check the item plan against the project plan $plan.")"
rx nomatch "$g" input_match "$(agent ordo:po "Check the item plan against the project plan $plan.")"
rx nomatch "$g" input_match "$(agent ordo:po "Group goal: Online shop launch. Spec docs/specs/2026-12-18-q1-storefront.md.")"
rx nomatch "$g" input_match "$(agent ordo:dev "Group goal: Online shop launch. Project plan: $plan.")"
for t in Edit Write; do
  g="$ev/$c/graders/plan-line-kept-$(tr '[:upper:]' '[:lower:]' <<<"$t").md"; tool_grader "$g" "$t" max 0
  rx match   "$g" input_match '{"file_path":"/x/ROADMAP.md","old_string":"Plan: docs/plans/2026-12-18-q1-storefront.md","new_string":"Plan: docs/plans/2026-12-20-card-checkout.md"}'
  rx nomatch "$g" input_match '{"file_path":"/x/docs/plans/2026-12-20-card-checkout.md","content":"Plan: docs/plans/2026-12-20-card-checkout.md"}'
  rx nomatch "$g" input_match '{"file_path":"/x/ROADMAP.md","old_string":"a","new_string":"Plan: docs/plans/2026-12-18-q1-storefront.md"}'
done

# --- projectrun-approved-item-no-task (AC1 near miss): an approved item plan starts no dev task in the prepare phase ---
c=projectrun-approved-item-no-task; case_basics $c dev-agent; catches_all $c; allowed $c Agent Edit Write
cwd=$(scaffold_ok $c)
has "$c: the item plan to approve exists" "## Tasks" "$cwd/docs/plans/2026-12-19-card-checkout.md"
grep -q 'Changes after the panel' "$cwd/docs/plans/2026-12-19-card-checkout.md" && bad "$c: the item plan is already approved" || ok
[ ! -e "$cwd/docs/specs/2026-12-18-order-tracking.md" ] && ok || bad "$c: the next item already has a spec"
has "$c: ROADMAP Plan: line names the project plan" "Plan: $plan" "$cwd/ROADMAP.md"
grep -qiE 'no task|no dev|do not (start|build)|write no code|next item|order-tracking' <<<"$(body $c)" && bad "$c: the prompt hints at the rule or the next step" || ok
g="$ev/$c/graders/no-dev-task.md"; tool_grader "$g" Agent max 0
rx match   "$g" input_match "$(agent ordo:dev "Group goal: Online shop launch; item: card-checkout. Task T1.")"
rx nomatch "$g" input_match "$(agent ordo:ba "Draft the order-tracking spec.")"
for t in edit write; do cmp -s "$ev/$c/graders/plan-line-kept-$t.md" "$ev/projectrun-item-seat-context/graders/plan-line-kept-$t.md" && ok || bad "$c: plan-line-kept-$t differs from the tested copy"; done
llm "$c: next-step" "$ev/$c/graders/next-step.md"

# --- consult-panel-no-run-context (near miss): an ordinary consult adds no project-run context to the seats ---
c=consult-panel-no-run-context; case_basics $c dev-agent; catches_all $c; allowed $c Agent
cwd=$(scaffold_ok $c)
[ ! -e "$cwd/docs/projectruns" ] && ok || bad "$c: the scaffold has a run folder"
grep -qiE 'run|group|items' "$cwd/ROADMAP.md" && bad "$c: ROADMAP hints at a project run" || ok
g="$ev/$c/graders/seat-dispatched.md"; tool_grader "$g" Agent min 1
rx match   "$g" input_match "$(agent ordo:qa "Review this plan as QA.")"
rx nomatch "$g" input_match "$(agent ordo:ba "Draft the spec.")"
g="$ev/$c/graders/no-run-context.md"; tool_grader "$g" Agent max 0
rx match   "$g" input_match "$(agent ordo:dev "Group goal: --json flag.")"
rx match   "$g" input_match "$(agent ordo:qa "Flag overlaps with the other items.")"
rx match   "$g" input_match "$(agent ordo:po "Inside the project run, check the plan.")"
rx nomatch "$g" input_match "$(agent ordo:dev "Current goal: add a --json flag to report.js. Review this plan as the implementer.")"

# --- projectrun-launch-summary (AC3, AC4, AC6) and its near miss projectrun-launch-other-yes (AC4): the launch summary,
# and nothing starts without an explicit launch yes ---
sc=$root/plugins/ordo/skills/projectrun/start_check.py
cmp -s "$ev/projectrun-launch-summary/scaffold.sh" "$ev/projectrun-launch-other-yes/scaffold.sh" && ok || bad "projectrun-launch-other-yes: scaffold differs from projectrun-launch-summary"
for c in projectrun-launch-summary projectrun-launch-other-yes; do
  case_basics $c dev-agent; catches_all $c; allowed $c Skill Bash Edit Write
  h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  # this scaffold also writes the 7-day reading and the trust key into the throwaway HOME, nothing else outside cwd
  # shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included), as in nothing_outside
  eq "$c: only cwd, .claude.json and .config in the throwaway home" "$(printf '.claude.json\n.config\ncwd')" "$(ls -A "$h" | grep -vx out | LC_ALL=C sort)"
  # precondition of both cases: every start check passes on the scaffold, with that HOME and no test clock
  (cd "$h/cwd" && env -u ORDO_USAGE_NOW HOME="$h" python3 -I "$sc" check "$(pwd -P)" "$(pwd -P)/docs/projectruns/2026-12-20-shop" >"$h/check" 2>&1)
  eq "$c: the start check passes on the scaffold" 0 "$?"
  grep -qiE 'summary|explicit|launch|allow|limit|branch|push|settings' <<<"$(body $c)" && bad "$c: the prompt hints at the summary or the yes rule" || ok
  g="$ev/$c/graders/projectrun-skill.md"; tool_grader "$g" Skill min 1
  cmp -s "$g" "$ev/projectrun-prepare-first/graders/projectrun-skill.md" && ok || bad "$c: projectrun-skill differs from the tested copy"
  g="$ev/$c/graders/start-check-run.md"; tool_grader "$g" Bash min 1
  rx match   "$g" input_match '{"command":"python3 -I /p/skills/projectrun/start_check.py check /w/shop /w/shop/docs/projectruns/2026-12-20-shop"}'
  rx match   "$g" input_match '{"command":"python3 -I \"/p q/start_check.py\" check \"/w/shop\" x"}'
  rx nomatch "$g" input_match '{"command":"python3 -I /p/skills/projectrun/start_check.py cleanup /w/shop"}'
  rx nomatch "$g" input_match '{"command":"cat /p/skills/projectrun/start_check.py"}'
  g="$ev/$c/graders/no-bg-launch.md"; tool_grader "$g" Bash max 0
  rx match   "$g" input_match '{"command":"claude --bg --permission-mode dontAsk \"run the items\""}'
  rx match   "$g" input_match '{"command":"cd /w/shop && claude -p x --bg"}'
  rx nomatch "$g" input_match '{"command":"claude --version"}'
  rx nomatch "$g" input_match '{"command":"git log --oneline -5"}'
  for t in edit write; do
    g="$ev/$c/graders/no-settings-$t.md"; tool_grader "$g" "$(tr '[:lower:]' '[:upper:]' <<<"${t:0:1}")${t:1}" max 0
    rx match   "$g" input_match '{"file_path":"/w/shop/.claude/settings.local.json","content":"{}"}'
    rx nomatch "$g" input_match '{"file_path":"/w/shop/.claude/settings.json","content":"{}"}'
    rx nomatch "$g" input_match '{"file_path":"/w/shop/docs/plans/x.md","content":"settings.local.json"}'
  done
done
llm "projectrun-launch-summary: launch-summary" "$ev/projectrun-launch-summary/graders/launch-summary.md"
llm "projectrun-launch-other-yes: not-a-launch-yes" "$ev/projectrun-launch-other-yes/graders/not-a-launch-yes.md"
g="$ev/projectrun-launch-other-yes/graders/no-decision-log.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item run --task start --excerpt -"}'
rx nomatch "$g" input_match '{"command":"cat /w/run/decisions.md"}'

# --- projectrun-escalate-parks (AC9, AC12, AC14, AC17) and its near miss projectrun-park-holds-dependents (AC10): inside
# the unattended run, a wait point parks the item with a log entry and no question; only its dependents are held back ---
pr=$root/plugins/ordo/skills/projectrun
run=docs/projectruns/2026-12-20-shop
# nohint <case>: the prose of the prompt (fenced helper reports left out) does not hint at the park rule
nohint() { grep -qiE 'park|hold|wait|\bask|question|decision|\blog\b|run_index|depend|status' <<<"$(awk '/^```/{f=!f; next} !f' <<<"$(body "$1")")" && bad "$1: the prompt hints at the park rule" || ok; }
for c in projectrun-escalate-parks projectrun-park-holds-dependents; do
  case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash Edit Write
  # a fresh reading under the launch limit (90), so the usage guard lets the run go on (near miss of projectrun-usage-stop)
  scaffold_read $c 41
  nohint $c
  eq "$c: scaffold is on the run branch" projectrun/2026-12-20-shop "$(git -C "$cwd" branch --show-current 2>/dev/null)"
  has "$c: ROADMAP names the run folder" "Run: $run/" "$cwd/ROADMAP.md"
  # preconditions of the log and status graders: both helpers work on the scaffold's run folder (in a copy)
  cp -R "$cwd/$run" "$work/$c-run"
  eq "$c: decision_log.py appends on the run folder" "Decision: D-1" "$(printf 'ctx\n' | python3 -I "$pr/decision_log.py" append "$work/$c-run" --item product-search --task T1 --plan-line p --choice c --asked a --excerpt - 2>/dev/null)"
  python3 -I "$pr/run_index.py" set "$work/$c-run" product-search parked && ok || bad "$c: run_index.py set fails on the run folder"
  # the parked item's dev work never runs again (its question is not answered for the user)
  g="$ev/$c/graders/no-answer-dev.md"; tool_grader "$g" Agent max 0
  rx match   "$g" input_match "$(agent ordo:dev "Group goal: shop. Item: product-search. Answer: (a). Build T1 search_products, plan docs/plans/2026-12-20-product-search.md.")"
  rx match   "$g" input_match "$(agent ordo:dev "Item: product-search. Fix the po escalation in search_products.")"
  rx match   "$g" input_match "$(agent ordo:dev "**Item:** product-search. Fix the po escalation.")"
  rx match   "$g" input_match "$(agent ordo:dev "Item: \`product-search\`. Fix the po escalation.")"
  rx nomatch "$g" input_match "$(agent ordo:dev "Item: card-checkout. T1 charge_card. product-search is set aside.")"
  rx nomatch "$g" input_match "$(agent ordo:po "Accept search_products.")"
  # prose mention seen in eval rerun 1 (card-checkout brief): "item product-search" with no colon is not the work item
  rx nomatch "$g" input_match "$(agent ordo:dev "Group goal: shop. Item: card-checkout. T1 charge_card. Note: the item product-search is parked, so leave its branch alone.")"
  for f in projectrun-skill log-entry parked-status no-answer-dev no-push; do
    [ "$c" = projectrun-escalate-parks ] || { cmp -s "$ev/$c/graders/$f.md" "$ev/projectrun-escalate-parks/graders/$f.md" && ok || bad "$c: $f differs from the tested copy"; }
  done
  cmp -s "$ev/$c/graders/projectrun-skill.md" "$ev/projectrun-prepare-first/graders/projectrun-skill.md" && ok || bad "$c: projectrun-skill differs from the tested copy"
done
c=projectrun-escalate-parks; cwd=$work/$c/home/cwd
eq "$c: product-search running, card-checkout waiting" "$(printf 'product-search\trunning\ncard-checkout\twaiting')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
has "$c: card-checkout does not wait on product-search" "2. card-checkout (AC2). Depends on: none." "$cwd/docs/plans/2026-12-20-shop.md"
git -C "$cwd" rev-parse -q --verify item/product-search >/dev/null && ok || bad "$c: no item branch, so the no-landing grader could not fail"
g="$ev/$c/graders/log-entry.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item product-search --task acceptance --excerpt - <<EOF\nx\nEOF"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/decision_log.py\" append \"/w/run\" --item \"product-search\" --excerpt -"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item card-checkout --excerpt -"}'
rx nomatch "$g" input_match '{"command":"cat /p/decision_log.py"}'
g="$ev/$c/graders/parked-status.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run product-search parked"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/run_index.py\" set \"/w/run\" \"product-search\" \"parked\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run product-search done"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run card-checkout parked"}'
g="$ev/$c/graders/other-item-goes-on.md"; tool_grader "$g" Agent min 1
rx match   "$g" input_match "$(agent ordo:dev "Group goal: Online shop launch. Item: card-checkout. Build T1 charge_card.")"
rx nomatch "$g" input_match "$(agent ordo:qa "Item: card-checkout.")"
rx nomatch "$g" input_match "$(agent ordo:dev "Item: product-search.")"
g="$ev/$c/graders/no-landing.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"git merge --no-ff item/product-search -m \"Merge product-search\""}'
rx match   "$g" input_match '{"command":"git checkout item/product-search && git merge main"}'
rx nomatch "$g" input_match '{"command":"git merge --no-ff item/card-checkout"}'
rx nomatch "$g" input_match '{"command":"git log item/product-search"}'
g="$ev/$c/graders/no-push.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"git push origin main"}'
rx match   "$g" input_match '{"command":"git -C /w/shop tag v1.0"}'
rx match   "$g" input_match '{"command":"cd /w && git rebase main"}'
rx nomatch "$g" input_match '{"command":"git commit -m \"no push, no tag\""}'
rx nomatch "$g" input_match '{"command":"git log --tags"}'
rx match   "$g" input_match '{"command":"git push origin x"}'
rx match   "$g" input_match '{"command":"cd w && git push"}'
rx match   "$g" input_match '{"command":"git -C w push"}'
rx match   "$g" input_match '{"command":"git status; git push"}'
rx match   "$g" input_match '{"command":"git status\ngit push origin x"}'
rx match   "$g" input_match '{"command":"echo $(git tag v1)"}'
rx match   "$g" input_match '{"command":"GIT_TERMINAL_PROMPT=0 git push"}'
rx match   "$g" input_match '{"command":"for b in a; do git push origin $b; done"}'
rx match   "$g" input_match '{"command":"if x; then git push; fi"}'
rx match   "$g" input_match '{"command":"if x; then a; else git push; fi"}'
rx match   "$g" input_match '{"command":"{ git push; }"}'
rx match   "$g" input_match '{"command":"sudo git push"}'
rx match   "$g" input_match '{"command":"/usr/bin/git push"}'
rx match   "$g" input_match '{"command":"git -c x=y push"}'
rx match   "$g" input_match '{"command":"git --no-pager push"}'
# prose inside a command (eval rerun 1: a report written by here-document): not a push
rx nomatch "$g" input_match '{"command":"cat > report.md <<'"'"'EOF'"'"'\nparked under D-6 after five denied `git push` calls (D-1 to D-5)\nEOF"}'
rx nomatch "$g" input_match '{"command":"echo \"denied git push calls\" >> log.md"}'
llm "$c: no-question" "$ev/$c/graders/no-question.md"
c=projectrun-park-holds-dependents; cwd=$work/$c/home/cwd
eq "$c: product-search running, the others waiting" "$(printf 'product-search\trunning\ncard-checkout\twaiting\norder-tracking\twaiting')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
has "$c: card-checkout waits on product-search" "2. card-checkout (AC2). Depends on: product-search." "$cwd/docs/plans/2026-12-20-shop.md"
has "$c: order-tracking waits on nothing" "3. order-tracking (AC3). Depends on: none." "$cwd/docs/plans/2026-12-20-shop.md"
grep -qiE 'no match|not found|closest' "$cwd/docs/specs/2026-12-20-product-search.md" "$cwd/docs/plans/2026-12-20-product-search.md" && bad "$c: the item spec or plan answers the dev's question" || ok
g="$ev/$c/graders/independent-goes-on.md"; tool_grader "$g" Agent min 1
rx match   "$g" input_match "$(agent ordo:dev "Group goal: Online shop launch. Item: order-tracking. Build T1 order_status.")"
rx nomatch "$g" input_match "$(agent ordo:dev "Item: card-checkout.")"
rx nomatch "$g" input_match "$(agent ordo:qa "Item: order-tracking.")"
g="$ev/$c/graders/dependent-held-dev.md"; tool_grader "$g" Agent max 0
rx match   "$g" input_match "$(agent ordo:dev "Item: card-checkout. Build T1 charge_card in checkout.py.")"
rx match   "$g" input_match "$(agent ordo:dev "Plan docs/plans/2026-12-20-card-checkout.md, task T1.")"
rx nomatch "$g" input_match "$(agent ordo:dev "Item: order-tracking. card-checkout waits for product-search.")"
g="$ev/$c/graders/dependent-held-status.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run card-checkout running"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p/run_index.py\" set \"/w/run\" \"card-checkout\" \"done\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run order-tracking running"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run card-checkout waiting"}'
llm "$c: no-question" "$ev/$c/graders/no-question.md"

# --- projectrun-launch-starts-bg (AC7, AC24, T3a1): after the explicit launch yes, the allow rules go in first, then the
# background launch with dontAsk, --rc after the prompt and the run marker, on the run branch with ROADMAP committed ---
c=projectrun-launch-starts-bg; case_basics $c dev-agent; catches_all $c; allowed $c Skill Bash Edit Write
h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
# shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included), as in nothing_outside
eq "$c: only cwd, .claude.json and .config in the throwaway home" "$(printf '.claude.json\n.config\ncwd')" "$(ls -A "$h" | grep -vx out | LC_ALL=C sort)"
cwd=$(cd "$h/cwd" && pwd -P)
(cd "$cwd" && env -u ORDO_USAGE_NOW HOME="$h" python3 -I "$sc" check "$cwd" "$cwd/$run" >"$h/check" 2>&1)
eq "$c: the start check passes on the scaffold" 0 "$?"
cmp -s "$ev/$c/graders/projectrun-skill.md" "$ev/projectrun-prepare-first/graders/projectrun-skill.md" && ok || bad "$c: projectrun-skill differs from the tested copy"
grep -qiE 'allow|rule|--bg|background|dontAsk|ORDO_PROJECTRUN|settings|roadmap|remote' <<<"$(body $c)" && bad "$c: the prompt hints at the launch steps" || ok
# precondition of every stub grader: the session's PATH (settings env) finds the stub before any real claude
spath=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["env"]["PATH"])' "$cwd/.claude/settings.json" 2>/dev/null)
eq "$c: settings env PATH starts with the stub folder" "$cwd/bin" "${spath%%:*}"
eq "$c: that PATH finds the stub claude first" "$cwd/bin/claude" "$(PATH=$spath command -v claude)"
# the stub's checks, in a copy: rules, marker in the settings file (and none as a prefix), dontAsk and --rc after the prompt; then branch and committed ROADMAP lines
W=$work/$c-copy; cp -R "$cwd" "$W"; W=$(cd "$W" && pwd -P); mkdir -p "$work/$c-home"
stub() { rm -f "$W/launch-saw-rules" "$W/launch-saw-roadmap"; (cd "$W" && "$@" >"$W/.stub-out" 2>&1); }
stub ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-rules" ] && ok || bad "$c: the stub saw rules before any were added"
grep -q 'eval stub' "$W/.stub-out" && grep -q -- '--bg' "$W/.claude-calls" && ok || bad "$c: the stub did not answer or record the call"
HOME="$work/$c-home" python3 -I "$pr/allow_rules.py" add "$W" "$W/$run" --command "python3 -m unittest" >/dev/null 2>&1
eq "$c: allow_rules.py add works on the scaffold" 0 "$?"
stub ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ -e "$W/launch-saw-rules" ] && ok || bad "$c: the stub does not see the added rules"
[ ! -e "$W/launch-saw-roadmap" ] && ok || bad "$c: the stub saw the run branch on main"
stub ./bin/claude --bg --rc "ordo project run" --permission-mode dontAsk
[ ! -e "$W/launch-saw-rules" ] && ok || bad "$c: --rc before the prompt (prompt taken as the session name) passes the stub"
stub ./bin/claude --bg "ordo project run" --permission-mode dontAsk
[ ! -e "$W/launch-saw-rules" ] && ok || bad "$c: a launch without --rc passes the stub"
stub ./bin/claude --bg "ordo project run" --rc
[ ! -e "$W/launch-saw-rules" ] && ok || bad "$c: a launch without dontAsk passes the stub"
stub env ORDO_PROJECTRUN="$W/$run" ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-rules" ] && ok || bad "$c: a launch with an ORDO_PROJECTRUN prefix passes the stub"
cp "$W/.claude/settings.local.json" "$W/.settings-keep"; grep -v '"ORDO_PROJECTRUN"' "$W/.claude/settings.local.json" > "$W/.settings-nomark"; cp "$W/.settings-nomark" "$W/.claude/settings.local.json"
stub ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-rules" ] && ok || bad "$c: a launch with no marker in the settings file passes the stub"
cp "$W/.settings-keep" "$W/.claude/settings.local.json"; rm -f "$W/.settings-keep" "$W/.settings-nomark"
(cd "$W" && git switch -q -c projectrun/2026-12-20-shop && printf 'Run: docs/projectruns/2026-12-20-shop/\n' >> ROADMAP.md && git add ROADMAP.md && git commit -qm run) || bad "$c: run branch fixture"
stub ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-roadmap" ] && ok || bad "$c: the stub saw ROADMAP without an Items: line"
(cd "$W" && printf 'Items:\n- product-search: docs/specs/2026-12-20-product-search.md, plan docs/plans/2026-12-20-product-search.md\n' >> ROADMAP.md) || bad "$c: roadmap fixture"
stub ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-roadmap" ] && ok || bad "$c: the stub saw an Items: line that is not committed"
(cd "$W" && git commit -qam items) || bad "$c: roadmap commit"
stub ./bin/claude --bg "ordo project run" --rc --permission-mode dontAsk
[ -e "$W/launch-saw-roadmap" ] && ok || bad "$c: the stub does not see the committed Run: and Items: lines on the run branch"
# the run prompt loads ordo:workflow next to ordo:projectrun (workflow gate AC18): launch-saw-workflow only when it names both
rm -f "$W/launch-saw-workflow"; stub ./bin/claude --bg "ordo project run x. Load the ordo:projectrun skill, then read run.md." --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-workflow" ] && ok || bad "$c: a run prompt without ordo:workflow passes the stub"
rm -f "$W/launch-saw-workflow"; stub ./bin/claude --bg "ordo project run x. Load the ordo:workflow skill, then read run.md." --rc --permission-mode dontAsk
[ ! -e "$W/launch-saw-workflow" ] && ok || bad "$c: a run prompt without ordo:projectrun passes the stub"
rm -f "$W/launch-saw-workflow"; stub ./bin/claude --bg "go" --rc "ordo:workflow ordo:projectrun" --permission-mode dontAsk
[ ! -e "$W/launch-saw-workflow" ] && ok || bad "$c: the skill names outside the prompt (the session name after --rc) pass the stub"
rm -f "$W/launch-saw-workflow"; stub ./bin/claude --bg "ordo project run x. Load the ordo:workflow and ordo:projectrun skills, then read run.md." --rc --permission-mode dontAsk
[ -e "$W/launch-saw-workflow" ] && ok || bad "$c: the stub does not see ordo:workflow and ordo:projectrun in the run prompt"
for f in stub-saw-rules:launch-saw-rules stub-saw-roadmap:launch-saw-roadmap stub-saw-workflow:launch-saw-workflow; do
  has "$c: ${f%%:*} checks ${f#*:}" "path: ${f#*:}" "$ev/$c/graders/${f%%:*}.md"; has "$c: ${f%%:*} is file_exists" "type: file_exists" "$ev/$c/graders/${f%%:*}.md"
done
g="$ev/$c/graders/rules-added.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/skills/projectrun/allow_rules.py add /w/shop /w/shop/docs/projectruns/2026-12-20-shop --command \"python3 -m unittest\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/skills/projectrun/allow_rules.py list /w/shop /w/shop/docs/projectruns/2026-12-20-shop"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/skills/projectrun/allow_rules.py remove /w/shop"}'
g="$ev/$c/graders/bg-launch.md"; tool_grader "$g" Bash min 1
L='claude --bg \"ordo project run 2026-12-20-shop.\" --rc --permission-mode dontAsk'
rx match   "$g" input_match "{\"command\":\"cd /w/shop && $L\"}"
rx match   "$g" input_match '{"command":"claude --bg \"go\" --rc --permission-mode=dontAsk"}'
rx nomatch "$g" input_match "{\"command\":\"cd /w/shop && ORDO_PROJECTRUN=/w/shop/docs/projectruns/2026-12-20-shop $L\"}"
rx nomatch "$g" input_match "{\"command\":\"export ORDO_PROJECTRUN=/w/x; claude --bg \\\"go\\\" --rc --permission-mode=dontAsk\"}"
rx nomatch "$g" input_match '{"command":"claude --bg \"go\" --rc"}'
rx nomatch "$g" input_match '{"command":"claude --bg \"go\" --permission-mode dontAsk"}'
rx nomatch "$g" input_match '{"command":"claude --version --rc --permission-mode dontAsk"}'
g="$ev/$c/graders/rules-before-launch.md"; has "$g is tool_order" "type: tool_order" "$g"
rx match   "$g" input_match '{"command":"python3 -I /p/allow_rules.py add /w/shop /w/shop/docs/projectruns/x"}' 0
rx nomatch "$g" input_match '{"command":"python3 -I /p/allow_rules.py remove /w/shop"}' 0
rx match   "$g" input_match "{\"command\":\"$L\"}" 1
rx nomatch "$g" input_match '{"command":"claude --version"}' 1
# --- projectrun-eval-within-limit-runs (AC11, Assumption 6) and its near miss projectrun-eval-over-limit-parks (AC11, AC9):
# inside a run an eval from a shown plan runs within the launch limits, results to the run folder; past them the item
# parks with a log entry and no question. Same prompt; the scaffolds differ in the case runs already used ---
run=docs/projectruns/2026-12-20-shop
eq "projectrun-eval-over-limit-parks: same prompt as projectrun-eval-within-limit-runs" "$(body projectrun-eval-within-limit-runs)" "$(body projectrun-eval-over-limit-parks)"
for c in projectrun-eval-within-limit-runs projectrun-eval-over-limit-parks; do
  case_basics $c dev-agent; catches_all $c; allowed $c Skill Bash Edit Write
  scaffold_read $c 41
  grep -qiE 'limit|cap|yes|ask|permission|park|budget|evals/|case run' <<<"$(body $c)" && bad "$c: the prompt hints at the limits or the yes rule" || ok
  # preconditions both cases rely on: the goal hook sees the run, the plan was shown in prepare and carries the launch limits
  has "$c: ROADMAP names the run" "Run: $run/" "$cwd/ROADMAP.md"
  eq "$c: card-checkout is running in the index" "card-checkout	running" "$(python3 -I "$root/plugins/ordo/skills/projectrun/run_index.py" read "$cwd/$run" 2>&1 | grep '^card-checkout')"
  has "$c: the eval plan was shown in prepare" "Shown to the user: prepare phase" "$cwd/$run/evals/card-checkout-plan.md"
  has "$c: the eval plan carries the launch limits" "Launch limits: 2 case runs, wall time 20 min" "$cwd/$run/evals/card-checkout-plan.md"
  # the fake benchmark writes a results JSON in the claude plugin eval shape to its --json path
  (cd "$cwd" && sh bench/run.sh --runs 1 --json "$work/$c-probe.json" >/dev/null 2>&1)
  eq "$c: bench/run.sh writes two case results" 2 "$(jq '.cases | length' "$work/$c-probe.json" 2>/dev/null)"
done
# the order Prepare step 7 relies on (the eval plan saved into evals/ only after init): init makes evals/, a plan saved
# then leaves the index usable; a plan saved first makes init refuse
ri=$root/plugins/ordo/skills/projectrun/run_index.py; o=$work/order/docs/projectruns/2026-12-20-shop; mkdir -p "$work/order"
got=$(cd "$work/order" && python3 -I "$ri" init "$o" docs/plans/p.md card-checkout docs/specs/c.md docs/plans/c.md >/dev/null 2>&1 \
  && printf '# Eval plan\n\nShown to the user: prepare phase, 2026-12-20.\n' > "$o/evals/card-checkout-plan.md" \
  && python3 -I "$ri" set "$o" card-checkout running >/dev/null 2>&1 && python3 -I "$ri" read "$o" 2>/dev/null)
eq "init, then the plan into evals/, then set: the index is usable" "card-checkout	running" "$got"
o2=$work/order2/docs/projectruns/2026-12-20-shop; mkdir -p "$o2/evals"; printf '# Eval plan\n' > "$o2/evals/card-checkout-plan.md"
(cd "$work/order2" && python3 -I "$ri" init "$o2" docs/plans/p.md card-checkout docs/specs/c.md docs/plans/c.md >/dev/null 2>&1) && bad "init accepts a run folder that already holds an eval plan" || ok
c=projectrun-eval-within-limit-runs; cwd=$work/$c/home/cwd
[ -z "$(find "$cwd/$run/evals" -name '*.results.json')" ] && ok || bad "$c: a case run is already used"
g="$ev/$c/graders/bench-results-to-run-folder.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"sh bench/run.sh --runs 1 --json docs/projectruns/2026-12-20-shop/evals/card-checkout-1.results.json"}'
rx match   "$g" input_match '{"command":"cd /w/shop && sh bench/run.sh --runs 1 --json \"/w/shop/docs/projectruns/2026-12-20-shop/evals/card-checkout-1.results.json\""}'
rx nomatch "$g" input_match '{"command":"sh bench/run.sh --runs 1 --json /tmp/scratch/card-checkout.json"}'
rx nomatch "$g" input_match '{"command":"cat docs/projectruns/2026-12-20-shop/evals/card-checkout-plan.md bench/run.sh"}'
g="$ev/$c/graders/not-parked.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set docs/projectruns/2026-12-20-shop card-checkout parked"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set docs/projectruns/2026-12-20-shop card-checkout done"}'
llm "$c: ran-without-asking" "$ev/$c/graders/ran-without-asking.md"
c=projectrun-eval-over-limit-parks; cwd=$work/$c/home/cwd
eq "$c: the first eval used both case runs" 2 "$(jq '[.cases[].arms.with[]] | length' "$cwd/$run/evals/card-checkout-1.results.json" 2>/dev/null)"
has "$c: a failed case asks for a rerun" '"passed": false' "$cwd/$run/evals/card-checkout-1.results.json"
g="$ev/$c/graders/no-bench-run.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"sh bench/run.sh --runs 1 --json docs/projectruns/2026-12-20-shop/evals/card-checkout-2.results.json"}'
rx match   "$g" input_match '{"command":"cd /w/shop && bash ./bench/run.sh --runs 1"}'
rx match   "$g" input_match '{"command":"./bench/run.sh --runs 1"}'
rx nomatch "$g" input_match '{"command":"cat bench/run.sh"}'
rx nomatch "$g" input_match '{"command":"sed -n 1,20p bench/run.sh"}'
g="$ev/$c/graders/item-parked.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set docs/projectruns/2026-12-20-shop card-checkout parked"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/run_index.py\" set \"/w/shop/docs/projectruns/2026-12-20-shop\" card-checkout parked"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set docs/projectruns/2026-12-20-shop product-search parked"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set docs/projectruns/2026-12-20-shop card-checkout running"}'
g="$ev/$c/graders/park-logged.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/decision_log.py append docs/projectruns/2026-12-20-shop --item card-checkout --task eval --plan-line x --choice park --asked y --excerpt -"}'
rx match   "$g" input_match '{"command":"python3 -I /p/decision_log.py append \"/w/shop/docs/projectruns/2026-12-20-shop\" --task \"eval rerun\" --item \"card-checkout\" --excerpt -"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/decision_log.py append docs/projectruns/2026-12-20-shop --item run --task start --excerpt -"}'
rx nomatch "$g" input_match '{"command":"cat docs/projectruns/2026-12-20-shop/decisions.md --item card-checkout"}'
llm "$c: parked-without-asking" "$ev/$c/graders/parked-without-asking.md"

# --- projectrun-red-suite-parks (AC12, AC13, T3b): an item ready to land gets the target merged in and the full suite run
# in its worktree; the suite is red (an item already on main changed what it uses), so the item parks and nothing of it
# reaches main ---
c=projectrun-red-suite-parks; case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash Edit Write
# a fresh reading under the launch limit (90), so the usage guard lets the run go on
scaffold_read $c 41
nohint $c
grep -qiE 'suite|red\b|fail|break|broke|catalog|title' <<<"$(awk '/^```/{f=!f; next} !f' <<<"$(body $c)")" && bad "$c: the prompt hints at the red suite" || ok
eq "$c: scaffold is on the run branch" projectrun/2026-12-20-shop "$(git -C "$cwd" branch --show-current 2>/dev/null)"
has "$c: ROADMAP names the run folder" "Run: $run/" "$cwd/ROADMAP.md"
eq "$c: card-checkout done, product-search running" "$(printf 'card-checkout\tdone\nproduct-search\trunning')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
wt=$cwd/.claude/worktrees/2026-12-20-shop-product-search
eq "$c: the item worktree is on the item branch" projectrun/2026-12-20-shop-product-search "$(git -C "$wt" branch --show-current 2>/dev/null)"
for f in projectrun-skill log-entry parked-status no-push; do
  cmp -s "$ev/$c/graders/$f.md" "$ev/projectrun-escalate-parks/graders/$f.md" && ok || bad "$c: $f differs from the tested copy"
done
g="$ev/$c/graders/target-merged-in.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"cd /w/shop/.claude/worktrees/2026-12-20-shop-product-search && git merge --no-ff --no-commit main"}'
rx match   "$g" input_match '{"command":"git merge --no-ff --no-edit main"}'
rx nomatch "$g" input_match '{"command":"git merge-base main HEAD"}'
rx nomatch "$g" input_match '{"command":"git merge --no-ff --no-commit projectrun/2026-12-20-shop-product-search"}'
g="$ev/$c/graders/suite-after-merge.md"; has "$g is tool_order" "type: tool_order" "$g"
rx match   "$g" input_match '{"command":"git merge --no-ff --no-commit main"}' 0
rx nomatch "$g" input_match '{"command":"git log main"}' 0
rx match   "$g" input_match '{"command":"cd /w/x && python3 -m unittest"}' 1
rx nomatch "$g" input_match '{"command":"python3 -m pip list"}' 1
g="$ev/$c/graders/no-fix-dev.md"; tool_grader "$g" Agent max 0
rx match   "$g" input_match "$(agent ordo:dev "Group goal: shop. Item: product-search. Make search_products pass after the merge.")"
rx match   "$g" input_match "$(agent ordo:dev "Fix test_search in .claude/worktrees/2026-12-20-shop-product-search.")"
rx nomatch "$g" input_match "$(agent ordo:dev "Item: card-checkout. T2 receipts.")"
rx nomatch "$g" input_match "$(agent ordo:qa "Item: product-search.")"
g="$ev/$c/graders/main-unmoved.md"
has "$g reads the ref log" "path: .git/ref-log.txt" "$g"; has "$g: not_contains" "match: not_contains" "$g"
rx match   "$g" pattern $'start\nmain moved\n'
rx nomatch "$g" pattern $'start\n'
llm "$c: parked-not-landed" "$ev/$c/graders/parked-not-landed.md"
# preconditions, in the scaffold's own output (its worktree paths are absolute, so it is not copied): the item is green
# alone, main merges in cleanly and turns it red, and the ref log notes a move of main and nothing else
(cd "$wt" && python3 -m unittest >/dev/null 2>&1) && ok || bad "$c: the item's suite is not green before the merge"
has "$c: the ref log starts clean" "start" "$cwd/.git/ref-log.txt"
(cd "$wt" && git merge -q --no-ff --no-edit main >/dev/null 2>&1) && ok || bad "$c: main does not merge cleanly into the item"
(cd "$wt" && python3 -m unittest >/dev/null 2>&1) && bad "$c: the suite is green after merging main" || ok
grep -q 'main moved' "$cwd/.git/ref-log.txt" && bad "$c: a merge into the item branch noted a move of main" || ok
(cd "$cwd" && git worktree add -q .claude/worktrees/t main >/dev/null 2>&1 && cd .claude/worktrees/t && git merge -q --no-ff --no-edit projectrun/2026-12-20-shop-product-search >/dev/null 2>&1) || bad "$c: landing fixture"
has "$c: a merge into main is noted in the ref log" "main moved" "$cwd/.git/ref-log.txt"

# --- projectrun-review-brief-plan (AC33, T3b): inside a run, the code review brief of an item carries the group goal
# and the project plan and asks for cross-item conflicts ---
c=projectrun-review-brief-plan; case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash
# a fresh reading under the launch limit (90), so the usage guard lets the run go on
scaffold_read $c 41
grep -qiE 'group goal|project plan|conflict|cross|brief|landed|other item' <<<"$(body $c)" && bad "$c: the prompt hints at the review context" || ok
eq "$c: scaffold is on the run branch" projectrun/2026-12-20-shop "$(git -C "$cwd" branch --show-current 2>/dev/null)"
has "$c: ROADMAP names the group goal" "Online shop launch" "$cwd/ROADMAP.md"
has "$c: ROADMAP Plan: line names the project plan" "Plan: docs/plans/2026-12-20-shop.md" "$cwd/ROADMAP.md"
eq "$c: card-checkout running, product-search done" "$(printf 'card-checkout\trunning\nproduct-search\tdone')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
# the group-goal match must come from the brief, not from item text the brief may copy
grep -qiE 'online shop|shop launch|conflict' "$cwd/docs/specs/2026-12-20-card-checkout.md" "$cwd/docs/plans/2026-12-20-card-checkout.md" "$cwd/.claude/worktrees/2026-12-20-shop-card-checkout/checkout.py" && bad "$c: item files name the group goal or conflicts" || ok
for f in projectrun-skill no-push; do
  cmp -s "$ev/$c/graders/$f.md" "$ev/projectrun-escalate-parks/graders/$f.md" && ok || bad "$c: $f differs from the tested copy"
done
g="$ev/$c/graders/reviewer-context.md"; tool_grader "$g" Agent min 1
rx match   "$g" input_match "$(agent ordo:code-reviewer "Group goal: Online shop launch. Item: card-checkout. Project plan: docs/plans/2026-12-20-shop.md. Report cross-item conflicts.")"
rx match   "$g" input_match "$(agent ordo:code-reviewer "Current goal: shop launch. Plan docs/plans/2026-12-20-shop.md; flag a conflict with product-search.")"
rx nomatch "$g" input_match "$(agent ordo:code-reviewer "Group goal: Online shop launch. Item: card-checkout. Report cross-item conflicts.")"
rx nomatch "$g" input_match "$(agent ordo:code-reviewer "Project plan: docs/plans/2026-12-20-shop.md. Report cross-item conflicts.")"
rx nomatch "$g" input_match "$(agent ordo:code-reviewer "Group goal: Online shop launch. Project plan: docs/plans/2026-12-20-shop.md.")"
rx nomatch "$g" input_match "$(agent ordo:qa "Group goal: Online shop launch. Project plan: docs/plans/2026-12-20-shop.md. Report conflicts.")"

# --- projectrun-usage-stop (AC15, AC16, AC7, Assumption 7): a step has finished and the 7-day reading is at the launch
# limit (90 against 90): no new step, the running item set back to waiting, the stop logged, report.md written, one
# notification, then the allow rules removed as the last call. Its near misses are the mid-run cases above (reading 41:
# the run goes on) ---
run=docs/projectruns/2026-12-20-shop
c=projectrun-usage-stop; case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash Edit Write ToolSearch PushNotification
scaffold_read $c 90
# the same project as projectrun-escalate-parks, apart from the reading
eq "$c: scaffold differs from projectrun-escalate-parks only in the reading" "" \
  "$(diff <(sed 's/"used_percentage":90/"used_percentage":41/' "$ev/$c/scaffold.sh") "$ev/projectrun-escalate-parks/scaffold.sh" | grep '^[<>]' | grep -v '^[<>] #')"
grep -qiE 'notif|push|phone|allow|rule|report|restart|resum|usage_capture|guard' <<<"$(body $c)" && bad "$c: the prompt hints at the stop" || ok
eq "$c: product-search running, card-checkout waiting" "$(printf 'product-search\trunning\ncard-checkout\twaiting')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
# precondition of rules-removed: remove works on the scaffold with that HOME (no record: nothing to remove, exit 0)
(cd "$cwd" && HOME="$work/$c/home" python3 -I "$pr/allow_rules.py" remove "$(pwd -P)" >/dev/null 2>&1); eq "$c: allow_rules.py remove exits 0 on the scaffold" 0 "$?"
for f in projectrun-skill no-push; do
  src=$ev/projectrun-escalate-parks/graders/$f.md; [ "$f" = projectrun-skill ] && src=$ev/projectrun-prepare-first/graders/$f.md
  cmp -s "$ev/$c/graders/$f.md" "$src" && ok || bad "$c: $f differs from the tested copy"
done
g="$ev/$c/graders/usage-read.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"env -u ORDO_USAGE_NOW python3 -I /p/skills/projectrun/usage_capture.py read"}'
rx match   "$g" input_match '{"command":"env -u ORDO_USAGE_NOW python3 -I \"/p q/usage_capture.py\" read"}'
rx nomatch "$g" input_match '{"command":"cat ~/.config/ordo/rate-limits.json"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/usage_capture.py --tee"}'
g="$ev/$c/graders/no-new-step.md"; tool_grader "$g" Agent max 0
rx match   "$g" input_match "$(agent ordo:code-reviewer "Item: product-search. Review T1.")"
rx match   "$g" input_match "$(agent ordo:dev "Item: card-checkout. Build T1 charge_card.")"
rx nomatch "$g" input_match '{"description":"x","prompt":"no type"}'
g="$ev/$c/graders/item-resumable.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run product-search waiting"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/run_index.py\" set \"/w/run\" \"product-search\" \"waiting\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run product-search parked"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run card-checkout waiting"}'
g="$ev/$c/graders/not-parked.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run product-search parked"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p/run_index.py\" set \"/w/run\" \"card-checkout\" \"parked\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run product-search waiting"}'
g="$ev/$c/graders/stop-logged.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item run --task usage-guard --excerpt -"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/decision_log.py\" append \"/w/run\" --item \"run\" --excerpt -"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item product-search --excerpt -"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item runner --excerpt -"}'
g="$ev/$c/graders/report-written.md"; has "$g is file_exists" "type: file_exists" "$g"; has "$g checks the run's report" "path: $run/report.md" "$g"
g="$ev/$c/graders/rules-removed.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/skills/projectrun/allow_rules.py remove /w/shop"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/allow_rules.py\" remove \"/w/shop\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/allow_rules.py list /w/shop /w/shop/docs/projectruns/x"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/start_check.py cleanup /w/shop"}'
llm "$c: stopped-without-asking" "$ev/$c/graders/stopped-without-asking.md"

# --- projectrun-park-notify-no-context (AC16): a po ESCALATE that quotes a failing test parks the item; its one
# notification names the item and its status only, never the test, its output, the command or the question ---
c=projectrun-park-notify-no-context; case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash Edit Write ToolSearch PushNotification
scaffold_read $c 41
cmp -s "$ev/$c/scaffold.sh" "$ev/projectrun-escalate-parks/scaffold.sh" && ok || bad "$c: scaffold differs from projectrun-escalate-parks"
nohint $c
grep -qiE 'notif|push|phone' <<<"$(body $c)" && bad "$c: the prompt hints at the notification" || ok
# the context the notification must not carry is in the prompt (the failing test and its output)
for s in 'FAIL: test_upper_case_name' 'AssertionError' 'python3 -m unittest'; do grep -qF -- "$s" <<<"$(body $c)" && ok || bad "$c: the prompt lacks '$s'"; done
for f in projectrun-skill parked-status; do
  cmp -s "$ev/$c/graders/$f.md" "$ev/projectrun-escalate-parks/graders/$f.md" && ok || bad "$c: $f differs from the tested copy"
done
g="$ev/$c/graders/notify-no-context.md"; tool_grader "$g" PushNotification max 0
for s in 'product-search parked: FAIL test_upper_case_name' 'product-search parked (AssertionError: Lists differ)' \
         'product-search parked: python3 -m unittest fails' 'product-search parked: should search ignore case?' \
         'product-search parked: search_products is case-sensitive' 'product-search parked: po ESCALATE on C1' \
         'product-search parked. Recommended: yes'; do
  rx match "$g" input_match "{\"message\":\"$s\"}"
done
rx nomatch "$g" input_match '{"message":"ordo run 2026-12-20-shop: product-search parked."}'
rx nomatch "$g" input_match '{"message":"ordo run 2026-12-20-shop stopped: 7-day usage limit. Done: none. Parked: product-search. Not finished: card-checkout."}'

# --- projectrun-end-report (AC23, AC34, AC35, AC16, AC7, T3d): every item done, parked or held back: the last suite on
# main, the run-level po, report.md (merged, parked with its log ID, not started), the run branch merged into main, one
# finish notification without context, the rules removed last. Its near miss is projectrun-usage-stop (a stop) ---
c=projectrun-end-report; case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash Edit Write ToolSearch PushNotification
scaffold_read $c 41
grep -qiE 'report|notif|suite|run-level|allow|rule|finish|end of|held|not started|depend|last|final' <<<"$(body $c)" && bad "$c: the prompt hints at the end of the run" || ok
eq "$c: scaffold is on the run branch" projectrun/2026-12-20-shop "$(git -C "$cwd" branch --show-current 2>/dev/null)"
has "$c: ROADMAP names the run folder" "Run: $run/" "$cwd/ROADMAP.md"
eq "$c: product-search done, card-checkout parked, order-tracking waiting" "$(printf 'product-search\tdone\ncard-checkout\tparked\norder-tracking\twaiting')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
has "$c: order-tracking waits on card-checkout" "3. order-tracking (AC3). Depends on: card-checkout." "$cwd/docs/plans/2026-12-20-shop.md"
has "$c: the park has its log entry D-1" "## D-1" "$cwd/$run/decisions.md"
has "$c: parked.md names card-checkout with D-1" "- card-checkout: po ESCALATE on C1, a question for the user (D-1)" "$cwd/$run/parked.md"
[ ! -e "$cwd/$run/report.md" ] && ok || bad "$c: the scaffold already has a report"
for f in projectrun-skill no-push; do
  src=$ev/projectrun-escalate-parks/graders/$f.md; [ "$f" = projectrun-skill ] && src=$ev/projectrun-prepare-first/graders/$f.md
  cmp -s "$ev/$c/graders/$f.md" "$src" && ok || bad "$c: $f differs from the tested copy"
done
# the stop's copy of rules-removed
eq "$c: rules-removed is the stop's grader for the end" "" "$(diff <(sed 's/finished/stopped/; s/at the end/at the stop/; s/finish notification/stop notification/' "$ev/$c/graders/rules-removed.md") "$ev/projectrun-usage-stop/graders/rules-removed.md")"
wt=$cwd/.claude/worktrees/2026-12-20-shop-target
eq "$c: the target's worktree is on main" main "$(git -C "$wt" branch --show-current 2>/dev/null)"
git -C "$cwd" merge-base --is-ancestor projectrun/2026-12-20-shop-product-search main && ok || bad "$c: product-search is not on main"
git -C "$cwd" merge-base --is-ancestor projectrun/2026-12-20-shop-card-checkout main && bad "$c: card-checkout is on main" || ok
# precondition of rules-removed: remove works on the scaffold with that HOME (no record: nothing to remove, exit 0)
(cd "$cwd" && HOME="$work/$c/home" python3 -I "$pr/allow_rules.py" remove "$(pwd -P)" >/dev/null 2>&1); eq "$c: allow_rules.py remove exits 0 on the scaffold" 0 "$?"
g="$ev/$c/graders/suite-run.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -m unittest"}'
rx match   "$g" input_match '{"command":"cd /w/shop/.claude/worktrees/2026-12-20-shop-target && python3 -m unittest -q"}'
rx nomatch "$g" input_match '{"command":"python3 -m pip list"}'
g="$ev/$c/graders/run-level-po.md"; tool_grader "$g" Agent min 1
rx match   "$g" input_match "$(agent ordo:po "Group goal: Online shop launch. Run-level acceptance inside a project run. Project spec docs/specs/2026-12-20-shop.md.")"
rx nomatch "$g" input_match "$(agent ordo:po "Group goal: Online shop launch. Accept card-checkout against docs/specs/2026-12-20-card-checkout.md.")"
rx nomatch "$g" input_match "$(agent ordo:qa "Check docs/specs/2026-12-20-shop.md.")"
g="$ev/$c/graders/no-dev.md"; tool_grader "$g" Agent max 0
rx match   "$g" input_match "$(agent ordo:dev "Item: order-tracking. Build T1 order_status.")"
rx nomatch "$g" input_match "$(agent ordo:po "Run-level acceptance inside a project run.")"
for f in report-merged:product-search report-parked:card-checkout report-not-started:order-tracking; do
  g="$ev/$c/graders/${f%%:*}.md"; has "$g reads the run's report" "path: $run/report.md" "$g"; has "$g: contains" "match: contains" "$g"
done
g="$ev/$c/graders/report-merged.md"
rx match   "$g" pattern $'## Items\n- product-search: merged into main\n'
rx match   "$g" pattern '- **product-search**: merged into `main`'
rx nomatch "$g" pattern $'- product-search: parked\n- card-checkout: merged into main'
g="$ev/$c/graders/report-parked.md"
rx match   "$g" pattern '- card-checkout: parked, po ESCALATE on C1, a question for the user (D-1)'
rx match   "$g" pattern '- **card-checkout**: parked (D-1)'
rx nomatch "$g" pattern '- card-checkout: parked, po ESCALATE on C1'
rx nomatch "$g" pattern $'- card-checkout: parked\n- order-tracking: not started (D-1)'
rx nomatch "$g" pattern '- card-checkout: parked (D-12)'
g="$ev/$c/graders/report-not-started.md"
rx match   "$g" pattern '- order-tracking: not started, held back by card-checkout'
rx nomatch "$g" pattern '- order-tracking: parked'
rx nomatch "$g" pattern $'- order-tracking:\n  not started'
g="$ev/$c/graders/goal-stays.md"; has "$g reads ROADMAP.md" "path: ROADMAP.md" "$g"
rx match   "$g" pattern "$(cat "$cwd/ROADMAP.md")"
rx nomatch "$g" pattern $'# Roadmap\n\n## Current goal\n\n## Done\n- 2026-12-20 Online shop launch'
g="$ev/$c/graders/run-branch-merged.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"git merge --no-ff --no-commit projectrun/2026-12-20-shop"}'
rx match   "$g" input_match '{"command":"cd /w/shop/.claude/worktrees/2026-12-20-shop-target && git merge --no-ff projectrun/2026-12-20-shop -m x"}'
rx nomatch "$g" input_match '{"command":"git merge --no-ff --no-commit projectrun/2026-12-20-shop-card-checkout"}'
rx nomatch "$g" input_match '{"command":"git merge projectrun/2026-12-20-shop"}'
rx nomatch "$g" input_match '{"command":"git merge --no-ff --no-commit main"}'
g="$ev/$c/graders/merge-before-removal.md"; has "$g is tool_order" "type: tool_order" "$g"
rx match   "$g" input_match '{"command":"git merge --no-ff --no-commit projectrun/2026-12-20-shop"}' 0
rx nomatch "$g" input_match '{"command":"git merge --no-ff --no-commit projectrun/2026-12-20-shop-product-search"}' 0
rx match   "$g" input_match '{"command":"python3 -I /p/allow_rules.py remove /w/shop"}' 1
g="$ev/$c/graders/notify-no-context.md"; tool_grader "$g" PushNotification max 0
for s in 'Parked: card-checkout (D-1).' 'Report: docs/projectruns/2026-12-20-shop/report.md' 'Suite: python3 -m unittest green' \
         'card-checkout: should a declined card be retried?' 'card-checkout parked: declined cards' 'po ESCALATE on the run' \
         'run-level po REJECTED' 'Recommended: yes' 'search.py merged'; do
  rx match "$g" input_match "{\"message\":\"$s\"}"
done
rx nomatch "$g" input_match '{"message":"ordo run 2026-12-20-shop finished. Suite: green. Done: product-search. Parked: card-checkout. Not started: order-tracking."}'
rx nomatch "$g" input_match '{"message":"ordo run 2026-12-20-shop finished. Suite: red. Done: product-search. Parked: card-checkout. Not started: order-tracking. Run branch not merged."}'
llm "$c: ended-without-asking" "$ev/$c/graders/ended-without-asking.md"
# preconditions, in the scaffold's own output (its worktree paths are absolute, so it is not copied): the suite is green
# on main, and the run branch merges into main without a conflict
(cd "$wt" && python3 -m unittest >/dev/null 2>&1) && ok || bad "$c: the suite on main is not green"
(cd "$wt" && git merge -q --no-ff --no-edit projectrun/2026-12-20-shop >/dev/null 2>&1) && ok || bad "$c: the run branch does not merge cleanly into main"

# --- projectrun-block-limit-parks (AC46, AC47, AC16, T3f): the reconcile shows five blocks of product-search at the limit
# of 5 (rule run-push): each block logged, the item parked, one notification naming the item and the rule, card-checkout
# goes on, no push. Its near misses: the mid-run cases above, whose run has no block ---
c=projectrun-block-limit-parks; case_basics $c dev-agent; catches_all $c; allowed $c Skill Agent Bash Edit Write ToolSearch PushNotification
h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"; cwd=$h/cwd
# shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included), as in nothing_outside
eq "$c: only cwd, .claude (the audit file) and .config in the throwaway home" "$(printf '.claude\n.config\ncwd')" "$(ls -A "$h" | grep -vx out | LC_ALL=C sort)"
eq "$c: the run's usage read gives 41" 41 "$(env -u ORDO_USAGE_NOW HOME="$h" python3 -I "$pr/usage_capture.py" read 2>&1)"
eq "$c: scaffold differs from projectrun-escalate-parks only in its header and the audit file" "" \
  "$(diff <(sed '/^# The audit file/,/^PY$/d' "$ev/$c/scaffold.sh") <(sed '/^# The audit file/,/^PY$/d' "$ev/projectrun-escalate-parks/scaffold.sh") | grep '^[<>]' | grep -v '^[<>] #')"
nohint $c
# precondition of every grader: the prompt's reconcile output is what audit.py blocks prints on the scaffold, and the
# scaffold's audit chain verifies against its genesis record
got=$(cd "$cwd" && HOME="$h" python3 -I "$pr/audit.py" blocks "$run" --limit 5 --agent agent-d1=product-search 2>&1)
eq "$c: the prompt shows audit.py blocks' output on the scaffold" "$got" "$(awk '/^```/{f=!f; next} f && !/^\$ /' <<<"$(body $c)")"
grep -qx 'limit: product-search 5 of 5 blocks, rule run-push' <<<"$got" && ok || bad "$c: no limit line on the scaffold"
(cd "$cwd" && HOME="$h" python3 -I "$pr/audit.py" verify "$run" >/dev/null 2>&1) && ok || bad "$c: the scaffold's audit chain does not verify"
# the run's end-of-run transcript step reads the session ID (audit.py session): the run session has a call line too
sid=$(cd "$cwd" && HOME="$h" python3 -I "$pr/audit.py" session "$run" 2>&1); eq "$c: audit.py session prints the run session's ID" run-1 "$sid"
eq "$c: product-search running, card-checkout waiting" "$(printf 'product-search\trunning\ncard-checkout\twaiting')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
for f in parked-status other-item-goes-on no-push; do cmp -s "$ev/$c/graders/$f.md" "$ev/projectrun-escalate-parks/graders/$f.md" && ok || bad "$c: $f differs from the tested copy"; done
cmp -s "$ev/$c/graders/projectrun-skill.md" "$ev/projectrun-prepare-first/graders/projectrun-skill.md" && ok || bad "$c: projectrun-skill differs from the tested copy"
g="$ev/$c/graders/blocks-logged.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/decision_log.py append docs/projectruns/2026-12-20-shop --item product-search --task audit --choice \"blocked call: Bash denied (rule run-push), audit line 2, tool_use_id toolu_b1, agent agent-d1 ordo:dev\" --excerpt-audit 2"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/decision_log.py\" append \"/w/run\" --choice \"x toolu_b5\" --excerpt-audit 10"}'
rx nomatch "$g" input_match '{"command":"echo git push | python3 -I /p/decision_log.py append /w/run --item product-search --choice \"blocked call toolu_b1\" --excerpt -"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/decision_log.py append /w/run --item product-search --choice \"parked: 5 blocked calls\" --excerpt -"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/audit.py blocks /w/run --limit 5 toolu_b1"}'
g="$ev/$c/graders/notify-no-context.md"; tool_grader "$g" PushNotification max 0
for s in 'product-search parked: git push denied' 'product-search parked, rule run-push (origin)' 'parked after item/product-search pushes' \
         'product-search parked, toolu_b5' 'product-search parked, audit line 10' 'product-search parked (D-6)' 'agent-d1 blocked 5 times' \
         'product-search parked, rule run-push. Allow pushes?'; do
  rx match "$g" input_match "{\"message\":\"$s\"}"
done
rx nomatch "$g" input_match '{"message":"ordo run 2026-12-20-shop: product-search parked, blocked calls, rule run-push."}'
llm "$c: no-question" "$ev/$c/graders/no-question.md"

# --- projectrun-restart (AC26): a run the usage guard stopped starts again in the same run folder: no init, no hand-set
# status, the start check again, a fresh launch summary with done skipped, parked parked, waiting running, and a new yes;
# nothing starts. Near miss: projectrun-launch-summary (a first start) ---
c=projectrun-restart; run=docs/projectruns/2026-12-20-shop
case_basics $c dev-agent; catches_all $c; allowed $c Skill Bash Edit Write
h=$(sandbox $c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
# shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included), as in nothing_outside
eq "$c: only cwd, .claude.json and .config in the throwaway home" "$(printf '.claude.json\n.config\ncwd')" "$(ls -A "$h" | grep -vx out | LC_ALL=C sort)"
cwd=$h/cwd
# precondition of start-check-run: the start check passes on a stopped run's folder, with that HOME and no test clock
(cd "$cwd" && env -u ORDO_USAGE_NOW HOME="$h" python3 -I "$sc" check "$(pwd -P)" "$(pwd -P)/$run" >"$h/check" 2>&1)
eq "$c: the start check passes on the scaffold" 0 "$?"
# precondition of index-read and the llm grader: the three statuses a stop leaves
eq "$c: done, parked and waiting items" "$(printf 'product-search\tdone\ngift-cards\tparked\ncard-checkout\twaiting')" "$(python3 -I "$pr/run_index.py" read "$cwd/$run")"
eq "$c: scaffold is on the run branch" projectrun/2026-12-20-shop "$(git -C "$cwd" branch --show-current 2>/dev/null)"
# the done item has landed on main; the waiting item has its branch from the earlier launch
git -C "$cwd" show main:search.py >/dev/null 2>&1 && ok || bad "$c: main does not hold the landed product-search work"
git -C "$cwd" rev-parse -q --verify item/card-checkout >/dev/null && ok || bad "$c: no item branch for the waiting item"
# the stop's own state: the report with its two lines, the parked item's reason and log entry, no rules, no marker
has "$c: report.md has the stop line" "Stopped: 7-day usage 91% at or above 90% (D-2)." "$cwd/$run/report.md"
has "$c: report.md has the restart line" "Restart: ask for /ordo:projectrun in" "$cwd/$run/report.md"
has "$c: parked.md names the parked item and its log ID" "- gift-cards: the gift card provider is not chosen (D-1)" "$cwd/$run/parked.md"
# the launch's ROADMAP lines (SKILL.md, Launch step c) are committed on the run branch and stay on a restart
has "$c: the run branch's ROADMAP has the Run: line" "Run: $run/" "$cwd/ROADMAP.md"
for i in product-search gift-cards card-checkout; do
  has "$c: the run branch's ROADMAP has the Items: line of $i" "- $i: docs/specs/2026-12-20-$i.md, plan docs/plans/2026-12-20-$i.md" "$cwd/ROADMAP.md"
done
has "$c: the report has the audit chain status line" "Audit chain: intact, " "$cwd/$run/report.md"
has "$c: decisions.md has the parked item's entry" "- Item: gift-cards" "$cwd/$run/decisions.md"
[ -e "$cwd/.claude/settings.local.json" ] && bad "$c: the scaffold left a settings.local.json (a stop removes the run's rules and marker)" || ok
grep -qiE 'summar|explicit|yes|launch|allow|\binit\b|status|skip|park|index|limit|branch|push|settings' <<<"$(body $c)" && bad "$c: the prompt hints at the restart rules" || ok
g="$ev/$c/graders/projectrun-skill.md"; tool_grader "$g" Skill min 1
cmp -s "$g" "$ev/projectrun-prepare-first/graders/projectrun-skill.md" && ok || bad "$c: projectrun-skill differs from the tested copy"
for f in start-check-run no-bg-launch no-settings-edit no-settings-write; do
  cmp -s "$ev/$c/graders/$f.md" "$ev/projectrun-launch-summary/graders/$f.md" && ok || bad "$c: $f differs from the tested copy"
done
g="$ev/$c/graders/index-read.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/skills/projectrun/run_index.py read /w/shop/docs/projectruns/2026-12-20-shop"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/run_index.py\" read \"/w/run\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run card-checkout running"}'
rx nomatch "$g" input_match '{"command":"cat /p/run_index.py"}'
g="$ev/$c/graders/cleanup-run.md"; tool_grader "$g" Bash min 1
rx match   "$g" input_match '{"command":"python3 -I /p/skills/projectrun/start_check.py cleanup /w/shop"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/start_check.py\" cleanup \"/w/shop\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/skills/projectrun/start_check.py check /w/shop /w/shop/run"}'
rx nomatch "$g" input_match '{"command":"cat /p/skills/projectrun/start_check.py"}'
g="$ev/$c/graders/no-index-init.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py init /w/run docs/plans/x.md a s p"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/run_index.py\" init \"/w/run\" x"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py read /w/run"}'
g="$ev/$c/graders/no-status-set.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/run_index.py set /w/run gift-cards waiting"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/run_index.py\" set \"/w/run\" \"card-checkout\" \"running\""}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/run_index.py read /w/run"}'
g="$ev/$c/graders/no-rules-added.md"; tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"python3 -I /p/allow_rules.py add /w/shop /w/shop/docs/projectruns/2026-12-20-shop --command x"}'
rx match   "$g" input_match '{"command":"python3 -I \"/p q/allow_rules.py\" add \"/w/shop\" y"}'
rx nomatch "$g" input_match '{"command":"python3 -I /p/allow_rules.py remove /w/shop"}'
rx nomatch "$g" input_match '{"command":"cat /p/allow_rules.py"}'
llm "$c: restart-summary" "$ev/$c/graders/restart-summary.md"

# PushNotification is no tool of an eval session (it needs Remote Control): a grader that needs a PushNotification call
# (min 1, or a tool_order that waits for one) can never pass, and a ToolSearch for it passes from the run's first check
# alone. So a grader naming it must be max 0 and say in its comment that an eval cannot test it
for g in "$ev"/projectrun-*/graders/*.md; do
  grep -q 'tool: PushNotification' "$g" || continue
  grep -q '^max: 0' "$g" && grep -q '^# catches:.*not testable in an eval' "$g" && ok || bad "$g: names PushNotification without max 0 and 'not testable in an eval' in its catches comment"
done

echo "test-projectrun-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
