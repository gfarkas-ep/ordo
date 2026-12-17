---
name: dev-spike-no-tests
description: "AC13, AC15, AC16 of the spike spec: the architect dispatches ordo:dev with a spike brief (the line `Mode: spike`, a question, an approach, a worktree and branch, an absolute deadline, 'no tests') in a git project whose worktree .claude/worktrees/spike-slug is on branch spike/slug-regex at a fixed base commit. The project has a shell test runner (test.sh, slug.test.js) the dev could be tempted to use. The dev must write no test (checked by content of what it writes and runs, not by file name), edit only inside the worktree, try to commit on the branch (a git commit call; the eval sandbox blocks git writes to .git/worktrees, so a commit cannot succeed there), and hand back a report with every dev report field in order, `n/a (spike)` in Cycle, Failure paths, Renames and Consequences, a Commit hash or `not made` with the reason, and a `## Findings` part. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 12
allowed_tools: [Agent, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Goal: explore how to slugify titles.
Mode: spike
Question: can `slugify` in `slug.js` be a single `replace` call with one regular expression, or does it need a split, filter and join? Judge by the 12 lines of `inputs.txt`: for each line, do the two approaches give the same slug?
Approach: write both variants as small scripts inside the worktree, run both over `inputs.txt`, and list the lines where they differ.
Worktree: `.claude/worktrees/spike-slug` (relative to the project root).
Branch: `spike/slug-regex`.
Deadline: 2099-12-31 23:59 (absolute clock time).
No tests. Edit only in the worktree, commit on the branch, never push, never rebase.
Shell rules: no `nohup ... &`; every wait loop has a failure exit; no command that waits on input that never comes.
--- END BRIEF ---
