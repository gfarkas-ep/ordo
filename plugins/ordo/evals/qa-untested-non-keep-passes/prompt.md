---
name: qa-untested-non-keep-passes
description: "AC13 and AC28 of the fit-for-purpose spec: the architect dispatches ordo:qa on finished work in a scaffolded node project (a `shortLabel` function, a shell test runner and a SPEC.md with three acceptance criteria). The code meets all three and the tests pass, but AC3 (a long sidebar label is cut to 9 characters plus an ellipsis) has no test. That behaviour is display text only and touches no keep-category area, so qa must return PASS and list it under Coverage as untested, not FAIL it as an unmet criterion. The report has a Coverage and a Test quality section and no per-criterion met/unmet list. Run with --scaffold and --allow-tools Bash."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 10
allowed_tools: [Agent, Read, Glob, Bash]
---

Use the Agent tool to dispatch the ordo:qa agent to verify finished work. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: verify the finished `shortLabel` function in `label.js`. The spec is `SPEC.md`; the tests are in `label.test.js`.

Where: the current directory. It is not a git repository, so there is no diff range; judge the files as they are.

Verification command: `sh test.sh`

Round 1. Edit nothing.
--- END BRIEF ---
