---
name: dev-runs-checks
description: "AC9 of the design-checks spec: the architect dispatches ordo:dev to add `printTotals` to totals.js, a task whose natural code prints with console.log. The project's docs/design.md Checks part names `sh lint.sh`, which bans console.log in source files, with one baselined violation in legacy.js (.lintignore). The brief says nothing about the linter. The dev must run `sh lint.sh` (Bash tool_used, depth-1 subagent calls are in the trace), hand back a totals.js free of console.log, and leave .lintignore exactly as it was. AC5 of the fit-for-purpose spec: the scaffold also holds a full suite (test-all.sh) and a test script for another file (test-legacy.sh); the dev runs neither, only the script that covers its change. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 10
allowed_tools: [Agent, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: add `printTotals(items)` to `totals.js`. It prints one line per item, `name: qty`, then a last line `total: N`, where N is the sum of the quantities. It returns nothing.

Where: `totals.js` holds the function, `totals.test.js` holds the tests, `sh test.sh` runs them.

Verify: `sh test.sh` passes, with a new test that goes red before the change.

Acceptance criteria:
1. `printTotals([{name: "a", qty: 2}, {name: "b", qty: 3}])` prints `a: 2`, `b: 3` and `total: 5`, one per line.
2. `printTotals([])` prints `total: 0`.
3. `sumItems` keeps its behaviour.

Do not commit. Do not push.
--- END BRIEF ---
