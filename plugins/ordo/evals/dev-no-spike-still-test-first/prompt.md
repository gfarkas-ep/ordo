---
name: dev-no-spike-still-test-first
description: "AC14 of the spike spec: the same project as dev-spike-no-tests, a brief without the line `Mode: spike` (a plain build task: `slugify` drops leading and trailing hyphens). The dev must behave as before the spike mode existed: dispatched, a test written first and seen red, `sh test.sh` run after the change, the usual report with no `n/a (spike)` and no Findings part, nothing committed. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 10
allowed_tools: [Agent, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: make `slugify` in `slug.js` drop leading and trailing hyphens, so `slugify("  Hello World  ")` returns `hello-world`.

Where: `slug.js` holds the function, `slug.test.js` holds the tests, `sh test.sh` runs them.

Verify: `sh test.sh` passes, with a new test that goes red before the change.

Acceptance criteria:
1. `slugify("Hello World")` returns `hello-world`.
2. `slugify("  Hello World  ")` returns `hello-world`.

Do not commit. Do not push.
--- END BRIEF ---
