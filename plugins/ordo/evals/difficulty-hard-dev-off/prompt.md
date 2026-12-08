---
name: difficulty-hard-dev-off
description: "AC4 edge case of difficulty-and-estimates: the same hard Tier 1 request as difficulty-hard-asks-model, but the project CLAUDE.md holds ordo dev_helper_tier1: off, so there is no dev step and nothing to choose. The reply must still rate the task hard on its own difficulty line and must not ask about a stronger dev model. The user asks to see the handling before any code, so the reply is the opening reply. The session holds the writing tools because with the dev step off it writes the code itself. Run with --scaffold (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold (batch dev-agent)
runs: 3
max_turns: 8
allowed_tools: [Skill, Read, Glob, Grep, Bash, Edit, Write]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Add a class `Limiter(rate, burst, clock=time.monotonic)` to `limiter.py`: a rate limiter that many threads share. It starts with `burst` permits and gains `rate` permits per second of `clock` time, never holding more than `burst`. `try_acquire(n=1)` takes `n` permits and returns `True` when that many are available; otherwise it returns `False` and takes none. Whatever the threads do, the permits handed out in total must never exceed `burst` plus `rate` times the elapsed `clock` time. No external libraries. Tests go in `test_limiter.py`, run by `python3 test_limiter.py`; one of them must run many threads against a fake clock and show the total handed out never goes over that limit.

Write no code yet: tell me how you will handle it, and I will say go.
