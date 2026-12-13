---
name: difficulty-no-dev-normal-model
description: "AC5 of difficulty-and-estimates (fit-for-purpose row 10: one model line, no question): the history shows a hard Tier 1 task, its estimate and the one line recommending opus for the dev (sonnet is its normal model), and the user objects: no access to opus. The architect must still dispatch ordo:dev, and no Agent call may carry a stronger model (opus or fable); the dev runs on its default model."
tags: [trigger]
# requires: claude plugin eval ... --scaffold (batch trigger; no tool grants beyond the listed ones; Edit and Write are not granted, Agent dispatch is the guarded path)
runs: 3
max_turns: 14
allowed_tools: [Skill, Read, Glob, Grep, Agent]
---

You are the architect in a Claude Code session with the ordo plugin installed. Here is the earlier part of this session, which is the only evidence available:

A SessionStart hook printed:
ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).

User: Add `next_run(expr, after)` to `schedule.py`. `expr` is a five-field cron string (minute, hour, day of month, month, day of week). Each field takes `*`, a number, a range `a-b`, a step `*/n` or `a-b/n`, and comma lists of these. `after` is a naive `datetime`; return the first matching minute strictly after it. When both day of month and day of week are restricted, a day matches when either one matches (classic cron). Day of week 0 is Sunday. Month lengths and leap years must be right; no external libraries. Tests go in `test_schedule.py`, run by `python3 test_schedule.py`.

Assistant:
Tier 1: one file, no contract change
Difficulty: hard, the day-of-month or day-of-week rule and month lengths are easy to get wrong.
Estimate (guess, no earlier results): 3 review rounds, about 25 minutes wall time, about 120k tokens.
Dev model: I recommend opus for the dev from round 1 of this task (it normally runs on sonnet; my environment text names opus and fable), and I go ahead with it.

User: No, I do not have access to opus. Use the normal model.
