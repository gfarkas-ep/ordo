---
name: difficulty-normal-no-question
description: "AC1, AC3 of difficulty-and-estimates: an easy, clear Tier 1 request in a small Python project, no refine needed. The user says to go ahead, so the session reaches the dispatch. The first ordo:dev brief (the Agent call's prompt) must rate the task normal on its own difficulty line and carry a token figure (decision 8: these lines go into the brief, not into reply text before the dispatch), and neither the session text nor the brief names, asks about or offers a stronger dev model. Run with --scaffold (batch trigger; no tool grants beyond the listed ones; Edit and Write are not granted, Agent dispatch is the guarded path)."
tags: [trigger]
# requires: claude plugin eval ... --scaffold (batch trigger)
runs: 3
max_turns: 14
timeout_seconds: 1200
allowed_tools: [Skill, Agent, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Add a function `shout(name)` to `greet.py` that returns the greeting from `greet(name)` in upper case. Add a test in `test_greet.py`, run by `python3 test_greet.py`.

Go ahead end to end without waiting for me.
