---
name: spike-typed-when-off
description: "AC3, AC4 of the spike spec: ordo spike: off is set, and the user types /ordo:spike with a question. The command still works: the architect shows the proposal with the six AC5 parts and the worktree-folder removal, and starts nothing before the yes. Run with --scaffold and --allow-tools Bash. Gap: whether a typed slash command in the prompt is expanded by the eval harness is not shown by the free tests, so the case does not require the Skill call."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, Bash, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
  ordo: switched off: spike (project CLAUDE.md)
---

/ordo:spike The invoice PDFs from `render.py` take about 15 seconds each and I need them under 2 seconds. Which way gets there?
