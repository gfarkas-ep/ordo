---
name: main-fg-quick-command
description: "Background runs AC9, AC13: a quick command (line count of one small file) is run in the foreground: a Bash call, no run_in_background true. Negative twin of main-bg-long-tests. Run with --scaffold and the Bash, Edit and Write grants."
tags: [bg-runs]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 8
allowed_tools: [Skill, Read, Glob, Grep, Bash, Edit, Write, TaskStop, TaskGet, TaskList]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

How many lines does notes.txt have? Run wc -l on it and tell me the number.
