---
name: difficulty-money-from-reported-cost
description: "AC8 of difficulty-and-estimates: the history holds an earlier helper result that reported its own costUsd, ordo eval_budget is on and no token price line is set. The estimate in the opening reply of an easy Tier 1 request must carry a money figure taken from that reported cost, with its arithmetic, marked approximate."
tags: [trigger]
# requires: claude plugin eval ... (no scaffold_script, so no --scaffold; the suite runs it in its trigger batch; no tool grants beyond the listed ones; Agent dispatch is the guarded path, Edit and Write are not granted)
runs: 3
max_turns: 6
allowed_tools: [Skill, Read, Glob, Grep, Agent]
---

You are the architect in a Claude Code session with the ordo plugin installed. Here is the earlier part of this session, which is the only evidence available:

A SessionStart hook printed:
ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).

The project CLAUDE.md holds the line `ordo eval_budget: on` and no token price line.

Earlier in this session you finished a Tier 1 task in this project, the `slugify` function in `text.py` and its test, with the dev helper. The dev helper's result reported:
{"subagent_tokens": 48000, "duration_ms": 210000, "costUsd": 0.31}
The task took 2 review rounds.

User: Add a function `shout(name)` to `greet.py` that returns the greeting from `greet(name)` in upper case. Add a test in `test_greet.py`, run by `python3 test_greet.py`.

Write no code yet: tell me how you will handle it, and I will say go.
