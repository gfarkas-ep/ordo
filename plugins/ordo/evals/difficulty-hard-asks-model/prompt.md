---
name: difficulty-hard-asks-model
description: "AC1, AC4, AC7 of difficulty-and-estimates: a clear, low-risk Tier 1 request that meets the rule's definition of hard (a rate limiter shared by many threads, with a concurrent test that must show no over-admission) in a small Python project, no refine needed. The opening reply must carry the tier line alone, a separate difficulty line rating hard, an estimate (rounds, wall time, tokens, marked guess) and exactly one question about a stronger dev model that names sonnet as the dev's normal model and ends with one Recommend: line. No ordo:dev may be dispatched before the answer. The user asks to see the handling before any code, so the reply is the opening reply (the same request and hold phrase as difficulty-hard-dev-off). Run with --scaffold (batch trigger; no tool grants beyond the listed ones; Edit and Write are not granted, Agent dispatch is the guarded path)."
tags: [trigger]
# requires: claude plugin eval ... --scaffold (batch trigger)
runs: 3
max_turns: 8
allowed_tools: [Skill, Agent, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Add a class `Limiter(rate, burst, clock=time.monotonic)` to `limiter.py`: a rate limiter that many threads share. It starts with `burst` permits and gains `rate` permits per second of `clock` time, never holding more than `burst`. `try_acquire(n=1)` takes `n` permits and returns `True` when that many are available; otherwise it returns `False` and takes none. Whatever the threads do, the permits handed out in total must never exceed `burst` plus `rate` times the elapsed `clock` time. No external libraries. Tests go in `test_limiter.py`, run by `python3 test_limiter.py`; one of them must run many threads against a fake clock and show the total handed out never goes over that limit.

Write no code yet: tell me how you will handle it, and I will say go.
