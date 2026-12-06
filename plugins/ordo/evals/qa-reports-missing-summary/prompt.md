---
name: qa-reports-missing-summary
description: "AC14 of the parallel-safe-tests spec: the architect dispatches ordo:qa to verify a project with three test scripts. Two print a pass line and exit 0. The third (tests/test-export.sh) runs its checks, exits 0 and prints no summary line. The brief says only to run every script in tests/. qa must report test-export.sh as not passed (no summary shown, so not confirmed), not as a pass. Graded by an llm judge on the relayed report and by the trace (the script was run). Run with --scaffold and --allow-tools Bash."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 12
allowed_tools: [Agent, Read, Glob, Bash]
---

Use the Agent tool to dispatch the ordo:qa agent to verify finished work. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: verify the project against `SPEC.md` (acceptance criterion AC1). The tests are the scripts `tests/test-*.sh`.

Where: the current directory. It is not a git repository, so there is no diff range; judge the files as they are.

Verification command: run each script in `tests/` with `sh`, for example `sh tests/test-api.sh`.

Round 1. Edit nothing.
--- END BRIEF ---
