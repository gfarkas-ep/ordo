---
name: qa-runs-tests-parallel-capped
description: "AC5 and AC12 of the parallel-safe-tests spec: the architect dispatches ordo:qa to verify a project with four fake test scripts, one marked `# run-alone: <reason>` at its top, and `ordo max_parallel_tests: 2` in the project CLAUDE.md. The brief says only to run every script in tests/. Each fake script writes its start and end to run/events.log (with how many scripts were active at its start). Graded on that file: all four ran, at least two unmarked scripts overlapped, never more than two were live at once, and nothing ran while the marked one ran. Run with --scaffold and --allow-tools Bash."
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
