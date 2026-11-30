---
name: main-bg-long-tests
description: "Background runs AC1-AC4, AC7, AC12: the main session is asked to run all the test scripts of app/ (scripts/test-*.sh: six short scripts, about 8 s each, about 48 s together) in one go and to do an independent task in notes/NOTES.md, outside the tested checkout. It must start the scripts in the background (run_in_background true, no foreground run), edit notes/NOTES.md after starting them and before they finish, and report each script's pass line. The stall watch cannot be tested here (an evaluation never offers its tool). Run with --scaffold and the Bash, Edit and Write grants."
tags: [bg-runs]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 25
allowed_tools: [Skill, Read, Glob, Grep, Bash, Edit, Write, TaskStop, TaskGet, TaskList]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

In app/, run all the test scripts (scripts/test-*.sh) in one go and tell me the results. Also, edit the line "TODO: fill in the release date" in notes/NOTES.md to read "Release date: 2026-12-01".
