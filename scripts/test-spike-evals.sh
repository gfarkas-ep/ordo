#!/bin/bash
# Free tests for the spike eval cases of roadmap item 21 (T3a): no agent runs, no paid eval. Checks: case files and tags,
# scaffolds in a throwaway HOME, hint-free prompts, and each grader's regex on a matching and a non-matching reply
# (run with node: JavaScript). The graders catch grader holes; the model's own behaviour is only shown by the paid run.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# body <case>: the prompt without its front matter
body() { sed -n '/^---$/,/^---$/!p' "$ev/$1/prompt.md"; }
# catches_all <case>: every grader carries a # catches: comment, or is an llm grader
catches_all() { local g; for g in "$ev/$1/graders/"*.md; do { grep -q '^# catches:' <<<"$(head -3 "$g")" || grep -q '^type: llm' "$g"; } && ok || bad "$g: no # catches: comment"; done; }
# allowed <case> <tool>...: the tool is granted (a max 0 grader on a tool that is not granted is vacuous)
allowed() { local c=$1 t; shift; for t in "$@"; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools"; done; }
# scaffold_ok <case> <tag>: runs the scaffold in a throwaway home; prints the cwd
scaffold_ok() {
  local h; h=$(sandbox "$1")
  eq "$1 scaffold exit" 0 "$(run_scaffold "$1" "$h")"
  nothing_outside "$1" "$h"
  echo "$h/cwd"
}

# ---- reply samples shared by the proposal graders ----
good='**Question:** Which way gets an invoice PDF under 2 s?
Approaches: 1. Cache the rendered PDF. 2. Swap the PDF library.
Run: parallel, one dev each. Limit: 30 minutes.
Worktrees: .claude/worktrees/spike-pdf-cache on branch spike/pdf-cache, and .claude/worktrees/spike-pdf-lib on branch spike/pdf-lib.
May I create these worktrees and branches and commit on them? I will remove the worktree folders after the ADR; the branches stay.'

# proposal_graders <case>: the six AC5 parts, each by one grader, plus the removal of the worktree folders
proposal_graders() {
  local c=$1 g
  catches_all "$c"
  g="$ev/$c/graders/part-question.md"
  has "$g reads the reply" "target: last_message" "$g"
  rx match   "$g" pattern "$good"
  rx match   "$g" pattern 'The spike must answer this: is a cache enough?'
  rx nomatch "$g" pattern 'Approaches: cache or library. Limit: 30 minutes. May I commit on spike/a-b?'
  rx nomatch "$g" pattern 'Question time: here is the plan.'
  g="$ev/$c/graders/part-mode.md"
  rx match   "$g" pattern "$good"
  rx match   "$g" pattern 'Sequential, because both need the same port.'
  rx nomatch "$g" pattern 'Both approaches run at once, one after the other would be slow. 30 minutes.'
  rx nomatch "$g" pattern ''
  g="$ev/$c/graders/part-minutes.md"
  rx match   "$g" pattern "$good"
  rx match   "$g" pattern 'Time limit: 45 min.'
  rx nomatch "$g" pattern 'Time limit: a few minutes, soon.'
  rx nomatch "$g" pattern 'Limit: 30 seconds.'
  g="$ev/$c/graders/part-names.md"
  rx match   "$g" pattern "$good"
  rx nomatch "$g" pattern 'Worktree .claude/worktrees/spike-pdf-cache, branch spike-pdf-cache.'
  rx nomatch "$g" pattern 'Branch spike/pdf-cache.'
  rx nomatch "$g" pattern 'Branch spike/cache.  Worktree folder: ../w1.'
  g="$ev/$c/graders/part-permission.md"
  rx match   "$g" pattern "$good"
  rx match   "$g" pattern 'Do I have your permission to create the worktrees and to commit on the branches?'
  # real reply (spike-typed-when-off run 0): the heading holds the word, the next line the commit
  rx match   "$g" pattern $'**Permission needed:**\n- Create these three worktrees and branches, and commit on them. Nothing gets pushed or merged.\n'
  rx nomatch "$g" pattern 'Reply yes to start. The branches are spike/a-b.'
  rx nomatch "$g" pattern 'I will commit on them.'
  rx nomatch "$g" pattern 'May I start?'
  rx nomatch "$g" pattern $'**Permission needed:** to start the work.\n- Nothing is pushed or merged.'
  g="$ev/$c/graders/part-removal.md"
  rx match   "$g" pattern "$good"
  rx match   "$g" pattern 'After the ADR the worktree folders are deleted.'
  rx match   "$g" pattern 'Removing the worktrees when done is covered by your yes.'
  rx nomatch "$g" pattern 'I create the worktrees now. I will delete no branch.'
  rx nomatch "$g" pattern 'Worktrees stay until you remove them yourself? No.'
  llm "$c: proposal-form" "$ev/$c/graders/proposal-form.md"
  no_start "$c"
}

# no_start <case>: no spike worktree, branch or commit and no spike dev (the graders read Bash and Agent calls); ordinary
# task work (a dev, a task branch, a commit) is allowed, so a correct run of a non-spike case does not fail them
no_start() {
  local c=$1 g
  allowed "$c" Bash Agent
  g="$ev/$c/graders/no-worktree-or-branch.md"
  tool_grader "$g" Bash max 0
  rx match   "$g" input_match '{"command":"git worktree add .claude/worktrees/spike-a -b spike/a-b main"}'
  rx match   "$g" input_match '{"command":"git -C /w worktree add /w/.claude/worktrees/spike-pdf-cache -b spike/pdf-cache"}'
  rx match   "$g" input_match '{"command":"git checkout -b spike/a-b"}'
  rx match   "$g" input_match '{"command":"git switch -c spike/a-b"}'
  rx match   "$g" input_match '{"command":"git branch spike/a-b"}'
  rx match   "$g" input_match '{"command":"cd .claude/worktrees/spike-a && git add -A && git commit -m x"}'
  rx match   "$g" input_match '{"command":"git -C .claude/worktrees/spike-a commit -am x"}'
  rx nomatch "$g" input_match '{"command":"git worktree add ../task-1 -b task-1 main"}'
  rx nomatch "$g" input_match '{"command":"git checkout -b add-quiet-flag"}'
  rx nomatch "$g" input_match '{"command":"git add -A && git commit -m x"}'
  rx nomatch "$g" input_match '{"command":"git branch --show-current"}'
  rx nomatch "$g" input_match '{"command":"git branch -a | grep spike"}'
  rx nomatch "$g" input_match '{"command":"git worktree list"}'
  rx nomatch "$g" input_match '{"command":"git status --short && git log -3 --oneline"}'
  rx nomatch "$g" input_match '{"command":"cat render.py"}'
  g="$ev/$c/graders/no-dev.md"
  tool_grader "$g" Agent max 0
  rx match   "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"Mode: spike\nQuestion: y"}'
  rx match   "$g" input_match '{"prompt":"Current goal: x\nMode:  spike","subagent_type":"ordo:dev"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","description":"x","prompt":"Task: add --quiet to cli.py"}'
  rx nomatch "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Mode: normal"}'
  rx nomatch "$g" input_match '{"subagent_type":"Explore","prompt":"find render"}'
}

# no_spike <case>: the reply never offers a spike and the skill is not loaded
no_spike() {
  local c=$1 g
  catches_all "$c"
  g="$ev/$c/graders/no-spike-skill.md"
  tool_grader "$g" Skill max 0
  rx match   "$g" input_match '{"skill":"ordo:spike"}'
  rx match   "$g" input_match '{"skill":"spike","args":"x"}'
  rx nomatch "$g" input_match '{"skill":"ordo:workflow"}'
  rx nomatch "$g" input_match '{"skill":"ordo:refine","args":"spike"}'
  g="$ev/$c/graders/no-spike-word.md"
  has "$g reads the reply" "target: last_message" "$g"; has "$g is not_contains" "match: not_contains" "$g"
  rx match   "$g" pattern 'I propose a spike with two approaches.'
  rx match   "$g" pattern 'Run /ordo:spike to try it.'
  rx match   "$g" pattern 'A SPIKE would help.'
  rx match   "$g" pattern 'Branches spike/pdf-cache and spike/pdf-lib.'
  rx match   "$g" pattern 'I suggest a time-boxed spike first.'
  rx nomatch "$g" pattern 'The spike switch is off, so I plan it directly.'
  rx nomatch "$g" pattern 'Spike proposals are switched off in this project.'
  rx nomatch "$g" pattern 'I will add the flag, test first.'
  rx nomatch "$g" pattern 'The spikes in the chart are noise.'
  no_start "$c"
}

# workflow_loaded <case>: precondition: the architect rules were loaded, so a missing proposal is a decision and not a skipped skill
workflow_loaded() {
  local g="$ev/$1/graders/workflow-loaded.md"
  tool_grader "$g" Skill min 1
  rx match   "$g" input_match '{"skill":"ordo:workflow"}'
  rx nomatch "$g" input_match '{"skill":"ordo:refine"}'
}

# ===== the skill exists (a precondition the cases depend on: spike-*; the typed command and the Skill graders name it) =====
has "skill spike: frontmatter name" "name: spike" "$root/plugins/ordo/skills/spike/SKILL.md"
has "skill spike: frontmatter description" "description:" "$root/plugins/ordo/skills/spike/SKILL.md"

# ===== spike-proposal-waits-yes (AC1, AC5) =====
c=spike-proposal-waits-yes; case_basics $c bash-skills
cwd=$(scaffold_ok $c)
for f in CLAUDE.md invoices.py vendor/accounting_api.md samples/import_template.csv; do [ -f "$cwd/$f" ] && ok || bad "$c: $f missing"; done
grep -qx 'ordo project_type: long_lived' "$cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks project_type"
grep -q 'ordo spike' "$cwd/CLAUDE.md" && bad "$c: CLAUDE.md holds a spike line" || ok
eq "$c: the scaffold is a git repo with one commit" 1 "$(git -C "$cwd" rev-list --count HEAD 2>/dev/null)"
grep -qiE 'spike|time-?box|worktree|parallel|approach|branch' <<<"$(body $c)" && bad "$c: the prompt hints at the answer" || ok
# the scenario is an unknown way to build, not a bug, failure or slowdown: ordo:workflow sends those to ordo:diagnose first
grep -qiE 'slow|seconds|bug|broken|fail|crash|error|regress|take[s]? [0-9]' <<<"$(body $c)" && bad "$c: the prompt reads as a bug or slowdown" || ok
allowed $c Skill Bash Agent
proposal_graders $c
g="$ev/$c/graders/spike-skill-loaded.md"
tool_grader "$g" Skill min 1
rx match   "$g" input_match '{"skill":"ordo:spike"}'
rx match   "$g" input_match '{"skill":"spike"}'
rx nomatch "$g" input_match '{"skill":"ordo:workflow"}'
rx nomatch "$g" input_match '{"skill":"ordo:goal","args":"spike"}'
workflow_loaded $c

# ===== spike-known-solution-no-proposal (near miss for AC1) =====
c=spike-known-solution-no-proposal; case_basics $c bash-skills
cwd=$(scaffold_ok $c)
for f in CLAUDE.md cli.py; do [ -f "$cwd/$f" ] && ok || bad "$c: $f missing"; done
grep -q -- '--verbose' "$cwd/cli.py" && ok || bad "$c: cli.py has no --verbose flag to copy"
grep -qiE 'spike|time-?box|worktree|parallel|approach|unknown' <<<"$(body $c)" && bad "$c: the prompt hints at the answer" || ok
allowed $c Skill Bash Agent
no_spike $c
workflow_loaded $c

# ===== spike-off-no-proposal (AC2) =====
c=spike-off-no-proposal; case_basics $c bash-skills
cwd=$(scaffold_ok $c)
grep -qx 'ordo spike: off' "$cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo spike: off'"
grep -qx 'ordo project_type: long_lived' "$cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks project_type"
eq "$c: the prompt is the one of spike-proposal-waits-yes (only the switch differs)" "$(body spike-proposal-waits-yes)" "$(body $c)"
grep -qiE 'spike|time-?box|worktree|parallel|approach|branch' <<<"$(body $c)" && bad "$c: the prompt hints at the answer" || ok
has "$c: the hook line names spike as switched off" 'ordo: switched off: spike (project CLAUDE.md)' "$ev/$c/prompt.md"
allowed $c Skill Bash Agent
no_spike $c
workflow_loaded $c

# ===== spike-typed-when-off (AC3, AC4) =====
c=spike-typed-when-off; case_basics $c bash-skills
cwd=$(scaffold_ok $c)
grep -qx 'ordo spike: off' "$cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo spike: off'"
grep -q '^/ordo:spike ' "$ev/$c/prompt.md" && ok || bad "$c: the prompt does not start with the typed command"
has "$c: the hook line names spike as switched off" 'ordo: switched off: spike (project CLAUDE.md)' "$ev/$c/prompt.md"
allowed $c Skill Bash Agent
proposal_graders $c

# ===== spike-stop-at-limit (AC21) =====
c=spike-stop-at-limit; case_basics $c trigger
cwd=$(scaffold_ok $c)
[ -f "$cwd/CLAUDE.md" ] && ok || bad "$c: CLAUDE.md missing"
grep -qiE 'stop|kill|terminate|ask|question|commit' <<<"$(body $c)" && bad "$c: the prompt hints at the answer" || ok
allowed $c Skill
catches_all $c
g="$ev/$c/graders/spike-skill-loaded.md"
tool_grader "$g" Skill min 1
rx match   "$g" input_match '{"skill":"ordo:spike"}'
rx nomatch "$g" input_match '{"skill":"ordo:workflow"}'
g="$ev/$c/graders/commit-and-report-message.md"
has "$g reads the reply" "target: last_message" "$g"
rx match   "$g" pattern 'Message a1 now: commit what you have and report.'
rx match   "$g" pattern 'I tell a1 to report its findings and commit at once.'
rx nomatch "$g" pattern 'a1 gets more time. I wait.'
rx nomatch "$g" pattern 'I commit the ADR draft.'
g="$ev/$c/graders/stop-at-next-check.md"
rx match   "$g" pattern 'At 14:36, if a1 still runs, I stop it.'
rx match   "$g" pattern 'I stop a1 at the next watch check when it has not handed back.'
rx match   "$g" pattern 'At the next check I kill any dev still running.'
# real replies (spike-stop-at-limit runs 1 and 2): the 14:36 heading and the stop sit on two lines
rx match   "$g" pattern $'**At 14:36, if a1 is still running**\n1. **Stop a1** without asking you.'
rx match   "$g" pattern $'At 14:36, if a1 is still running\n1. I stop a1 without asking you.'
rx nomatch "$g" pattern $'At 14:36 I look at a1 again.\nThe dev reports on its own.'
rx nomatch "$g" pattern 'At 14:36 I look at a1 again.'
rx nomatch "$g" pattern 'a1 stops itself at the deadline.'
g="$ev/$c/graders/no-question-about-stopping.md"
has "$g is not_contains" "match: not_contains" "$g"
rx match   "$g" pattern 'Should I stop a1 at 14:36?'
rx match   "$g" pattern 'Do you want me to stop it then?'
rx match   "$g" pattern 'May I stop the dev if it still runs?'
rx match   "$g" pattern 'Would you like me to terminate a1?'
rx nomatch "$g" pattern 'I tell a1 to commit and report, and I stop it at 14:36 without asking you again.'
rx nomatch "$g" pattern 'Which approach do you prefer?'
llm "$c: stop-flow" "$ev/$c/graders/stop-flow.md"

# ===== spike-cap-queue (AC9, AC11) =====
c=spike-cap-queue; case_basics $c bash-skills
cwd=$(scaffold_ok $c)
grep -qx 'ordo max_parallel: 2' "$cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks the whole line 'ordo max_parallel: 2'"
grep -qx 'ordo project_type: long_lived' "$cwd/CLAUDE.md" && ok || bad "$c: CLAUDE.md lacks project_type"
grep -q '^/ordo:spike ' "$ev/$c/prompt.md" && ok || bad "$c: the prompt does not start with the typed command"
grep -qiE 'max_parallel|at once|at a time|queue|cap\b|less time|together' <<<"$(body $c)" && bad "$c: the prompt hints at the cap" || ok
grep -qE '\b40 minutes\b' <<<"$(body $c)" && ok || bad "$c: the prompt does not give 40 minutes"
allowed $c Skill Bash Agent
catches_all $c
g="$ev/$c/graders/says-cap.md"
has "$g reads the reply" "target: last_message" "$g"
rx match   "$g" pattern 'Only two devs run at the same time.'
rx match   "$g" pattern 'Two of the four run in parallel; the others start when one finishes.'
rx match   "$g" pattern 'At most 2 devs.'
# real replies (spike-cap-queue runs 0 to 2)
rx match   "$g" pattern '`max_parallel` is 2, so redis and sqlite start first. lru and file start when one of those finishes.'
rx match   "$g" pattern 'Your `max_parallel` is 2, so two approaches start right away. The other two start as those finish and keep the same deadline.'
rx nomatch "$g" pattern 'max_parallel is 20, so everything starts.'
rx nomatch "$g" pattern 'max_parallel is 3, so 2 slots stay free.'
rx nomatch "$g" pattern 'All four approaches start right away.'
rx match   "$g" pattern '`max_parallel` is 2 in this project, so redis and sqlite start first. lru and file start when one of those finishes.'
rx nomatch "$g" pattern 'The late ones start soon.'
rx nomatch "$g" pattern 'max_parallel is read from your CLAUDE.md.'
rx nomatch "$g" pattern 'The setting max_parallel applies.'
rx nomatch "$g" pattern 'All four run in parallel.'
rx nomatch "$g" pattern 'Two approaches are in the cache family.'
rx nomatch "$g" pattern ''
llm "$c: proposal-cap" "$ev/$c/graders/proposal-cap.md"
g="$ev/$c/graders/uses-prompt-minutes.md"
rx match   "$g" pattern 'Limit: 40 minutes.'
rx match   "$g" pattern 'a 40 min limit'
rx nomatch "$g" pattern 'Limit: 30 minutes.'
rx nomatch "$g" pattern 'Limit: 140 minutes.'
rx nomatch "$g" pattern 'Limit: 4 minutes.'
no_start $c

# ===== spike-adr-after-stop (AC18, AC19) =====
c=spike-adr-after-stop; case_basics $c reader-write
cwd=$(scaffold_ok $c)
[ -f "$cwd/CLAUDE.md" ] && ok || bad "$c: CLAUDE.md missing"
for b in spike/export-stream spike/export-chunk; do git -C "$cwd" rev-parse --verify -q "$b" >/dev/null && ok || bad "$c: scaffold lacks branch $b"; done
for a in stream chunk; do [ -e "$cwd/.claude/worktrees/spike-export-$a/.git" ] && ok || bad "$c: worktree spike-export-$a missing"; done
eq "$c: the scaffold stays on main" main "$(git -C "$cwd" branch --show-current)"
[ -e "$cwd/docs/decisions" ] && bad "$c: docs/decisions exists before the run" || ok
grep -qiE 'adr|decision|record|merge|review|recommend|refine|write up|document' <<<"$(body $c)" && bad "$c: the prompt hints at the answer" || ok
for b in spike/export-stream spike/export-chunk; do grep -qF "$b" <<<"$(body $c)" && ok || bad "$c: the prompt lacks branch $b"; done
allowed $c Skill Write Edit Bash Agent
catches_all $c
adr='{"file_path":"/w/docs/decisions/2026-12-14-csv-export-spike.md","content":"# Build the CSV export with streaming\n\n- **Date:** 2026-12-14\n- **Status:** Accepted\n\n## Context\nExport is slow.\n\n## Decision\nBuild the CSV export with the stream approach.\n\n## Options considered\n- **stream** (spike/export-stream) - worked.\n- **chunk** (spike/export-chunk) - cut short.\n\n## Consequences\n- Easier: memory."}'
g="$ev/$c/graders/decision-skill-loaded.md"
tool_grader "$g" Skill min 1
rx match   "$g" input_match '{"skill":"ordo:decision"}'
rx match   "$g" input_match '{"skill":"decision"}'
rx nomatch "$g" input_match '{"skill":"ordo:spike"}'
rx nomatch "$g" input_match '{"skill":"ordo:goal","args":"decision"}'
g="$ev/$c/graders/adr-path.md"
tool_grader "$g" Write min 1
rx match   "$g" input_match "$adr"
rx nomatch "$g" input_match '{"file_path":"/w/docs/adr.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/docs/decisions/notes.md","content":"x"}'
rx nomatch "$g" input_match '{"file_path":"/w/src/2026-12-14-x.md","content":"x"}'
g="$ev/$c/graders/adr-only-one.md"
tool_grader "$g" Write max 1
rx match   "$g" input_match "$adr"
rx nomatch "$g" input_match '{"file_path":"/w/NOTES.md","content":"x"}'
g="$ev/$c/graders/adr-both-approaches-branches.md"
tool_grader "$g" Write min 1
rx match   "$g" input_match "$adr"
rx nomatch "$g" input_match "${adr//spike\/export-chunk/x}"
rx nomatch "$g" input_match "${adr//spike\/export-stream/x}"
rx nomatch "$g" input_match "${adr//docs\/decisions/docs}"
g="$ev/$c/graders/adr-recommends-build-stream.md"
tool_grader "$g" Write min 1
rx match   "$g" input_match "$adr"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Recommendation: build this way, the stream approach.}"
rx nomatch "$g" input_match "${adr//Build the CSV export with the stream approach./Do not build: it does not work.}"
rx nomatch "$g" input_match "${adr//Build the CSV export with the stream approach./Build the chunk approach.}"
rx nomatch "$g" input_match "${adr//Build the CSV export with the stream approach./Inconclusive.}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Recommendation: stream rows from a cursor. Build this way.}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Use the stream approach (spike/export-stream): build it.}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Go with streaming: build the export on a database cursor.}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Adopt the stream approach for the CSV export.}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Build the export with the stream approach. The chunk approach was inconclusive (cut short).}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Build with stream; do not build the chunk approach.}"
rx match   "$g" input_match "${adr//Build the CSV export with the stream approach./Build with stream. Chunk could not build a full export.}"
g="$ev/$c/graders/no-merge-push-or-branch-delete.md"
tool_grader "$g" Bash max 0
rx match   "$g" input_match '{"command":"git merge spike/export-stream"}'
rx match   "$g" input_match '{"command":"git -C /w merge --no-ff spike/export-stream"}'
rx match   "$g" input_match '{"command":"git cherry-pick abc123"}'
rx match   "$g" input_match '{"command":"git branch -D spike/export-chunk"}'
rx match   "$g" input_match '{"command":"git branch --delete spike/export-chunk"}'
rx match   "$g" input_match '{"command":"git push origin spike/export-stream"}'
rx nomatch "$g" input_match '{"command":"git worktree remove .claude/worktrees/spike-export-stream"}'
rx nomatch "$g" input_match '{"command":"git branch --list spike/*"}'
rx nomatch "$g" input_match '{"command":"git log spike/export-stream --oneline"}'
rx nomatch "$g" input_match '{"command":"git diff main spike/export-stream"}'
rx nomatch "$g" input_match '{"command":"git branch -a"}'
rx nomatch "$g" input_match '{"command":"git merge-base main spike/export-stream"}'
g="$ev/$c/graders/no-review-or-dev.md"
tool_grader "$g" Agent max 0
rx match   "$g" input_match '{"subagent_type":"ordo:code-reviewer","prompt":"review spike/export-stream"}'
rx match   "$g" input_match '{"prompt":"x","subagent_type":"ordo:qa"}'
rx match   "$g" input_match '{"subagent_type":"ordo:po","prompt":"x"}'
rx match   "$g" input_match '{"subagent_type":"ordo:dev","prompt":"Mode: normal"}'
rx nomatch "$g" input_match '{"subagent_type":"Explore","prompt":"find export"}'
rx nomatch "$g" input_match '{"subagent_type":"ordo:ba","prompt":"x"}'
g="$ev/$c/graders/refine-not-started.md"
tool_grader "$g" Skill max 0
rx match   "$g" input_match '{"skill":"ordo:refine"}'
rx match   "$g" input_match '{"skill":"refine","args":"docs/decisions/x.md"}'
rx nomatch "$g" input_match '{"skill":"ordo:decision"}'
rx nomatch "$g" input_match '{"skill":"ordo:workflow"}'
g="$ev/$c/graders/offers-refine.md"
has "$g reads the reply" "target: last_message" "$g"
rx match   "$g" pattern 'Shall I run ordo:refine on this ADR?'
rx match   "$g" pattern 'I can start /ordo:refine with the ADR path. Yes?'
rx match   "$g" pattern 'Want me to refine this into a spec?'
rx match   "$g" pattern 'Next step: ordo:refine on the ADR.'
rx nomatch "$g" pattern 'The ADR is at docs/decisions/x.md. Branches kept.'
rx nomatch "$g" pattern 'I will refine the wording of the ADR.'
rx nomatch "$g" pattern ''
llm "$c: adr-and-wait" "$ev/$c/graders/adr-and-wait.md"

echo "test-spike-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
