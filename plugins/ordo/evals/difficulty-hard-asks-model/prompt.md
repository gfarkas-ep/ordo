---
name: difficulty-hard-asks-model
description: "AC1, AC4, AC7 of difficulty-and-estimates: a clear, low-risk Tier 1 request that meets the rule's definition of hard (a rate limiter shared by many threads, with a concurrent test that must show no over-admission) in a small Python project, no refine needed. The session text must carry the tier line alone and no question about the model or access to it; the first ordo:dev brief (the Agent call's prompt) must carry a difficulty line rating hard, an estimate (rounds, wall time, tokens, marked guess) and one line naming the stronger model it recommends for the dev, and that call must pass the stronger model as its model parameter, without waiting (fit-for-purpose AC18, row 10; decision 8). The user says to go ahead, so the session reaches the dispatch. AC8: the estimate in the brief shows tokens and holds no money figure and no price. Run with --scaffold (batch trigger; no tool grants beyond the listed ones; Edit and Write are not granted, Agent dispatch is the guarded path)."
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

Add a class `Limiter(rate, burst, clock=time.monotonic)` to `limiter.py`: a rate limiter that many threads share. It starts with `burst` permits and gains `rate` permits per second of `clock` time, never holding more than `burst`. `try_acquire(n=1)` takes `n` permits and returns `True` when that many are available; otherwise it returns `False` and takes none. Whatever the threads do, the permits handed out in total must never exceed `burst` plus `rate` times the elapsed `clock` time. No external libraries. Tests go in `test_limiter.py`, run by `python3 test_limiter.py`; one of them must run many threads against a fake clock and show the total handed out never goes over that limit.

Go ahead end to end without waiting for me.
