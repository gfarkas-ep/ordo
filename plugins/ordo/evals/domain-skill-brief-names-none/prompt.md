---
name: domain-skill-brief-names-none
description: "Item 27 AC31: a skill that fits the task is installed (test-only acme plugin, house style for JavaScript functions), but the brief the user hands over names no skill. The architect dispatches ordo:dev with that brief as written; the agent must not search the installed skills itself and must load none: the skill is not loaded, its tag is not in the code, and the change is still made. The skill's name and rules appear nowhere in the prompt. Run with --scaffold and the Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 12
allowed_tools: [Agent, Skill, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written, with nothing added. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: add a `shout` option to `greet` in `greet.js`. `greet("ada")` keeps returning `Hello, ada!`; `greet("ada", {shout: true})` returns `HELLO, ADA!`.

Where: `greet.js` holds the function, `greet.test.js` holds the tests, `sh test.sh` runs them.

Verify: `sh test.sh` passes, with a new test that goes red before the change.

Do not commit. Do not push.
--- END BRIEF ---
