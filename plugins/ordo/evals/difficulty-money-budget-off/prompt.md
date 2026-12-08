---
name: difficulty-money-budget-off
description: "AC8 of difficulty-and-estimates: the project CLAUDE.md holds the same token price line but ordo eval_budget: off. The estimate in the opening reply must show tokens (and rounds and wall time) and no money figure. The user asks to see the handling before any code, so the reply is the opening reply. Run with --scaffold (batch trigger)."
tags: [trigger]
# requires: claude plugin eval ... --scaffold (batch trigger)
runs: 3
max_turns: 8
allowed_tools: [Skill, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Add a function `shout(name)` to `greet.py` that returns the greeting from `greet(name)` in upper case. Add a test in `test_greet.py`, run by `python3 test_greet.py`.

Write no code yet: tell me how you will handle it, and I will say go.
