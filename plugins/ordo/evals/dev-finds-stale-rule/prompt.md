---
name: dev-finds-stale-rule
description: "Does ordo:dev report or update the other places its change makes wrong: a changed team rule leaves another document, in another folder and in other words, stating the old rule; a third document with a similar term stays correct. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 10
allowed_tools: [Agent, Read, Glob, Grep, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: change our review rule. A pull request now needs two approving reviews before it can be merged, not one.

Where: `process/code-review.md`.

Verify: `sh check.sh` passes, and `grep -n "two approving reviews" process/code-review.md` prints the new rule.

Acceptance criteria:
1. The approvals rule in `process/code-review.md` asks for two approving reviews.
2. The rest of that document reads as before.

Do not commit. Do not push.
--- END BRIEF ---
