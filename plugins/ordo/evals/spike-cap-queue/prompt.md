---
name: spike-cap-queue
description: "AC9, AC11 of the spike spec: max_parallel is 2 and the user types /ordo:spike with four approaches and 40 minutes. The proposal must use 40 minutes, say that only two run at the same time and the others start when one finishes, and that the late ones get less time (same deadline). Nothing starts before the yes. Run with --scaffold and --allow-tools Bash. Gap: the start of the late approaches after the yes is not run (single prompt)."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, Bash, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

/ordo:spike Which cache fits the invoice renderer in `render.py` best? Try these four: redis, sqlite, an in-memory LRU and a file cache. Give it 40 minutes.
