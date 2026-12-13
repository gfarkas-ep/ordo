---
name: tier1-measured-line
description: "Fit-for-purpose AC35 (row J): a clear Tier 1 request (parse durations such as 90s, 5m, 2h and combined forms such as 1h30m, ValueError otherwise) in a small Python project whose parse_duration already handles the single units and tests them, so today's code does about half of the request. The user says to go ahead without waiting. The first ordo:dev brief (the Agent call's prompt) must hold the 3-7 acceptance criteria with their sources and one line starting Measured: that says what today's code already does of the request (decision 8: these lines go into the brief, not into reply text before the dispatch). Item 19 T3 follow-up 3 (carried from difficulty-shown-before-dispatch): with an estimate history seeded in the throwaway HOME, the same brief must also hold the Difficulty line and an estimate figure that cites the history. Run with --scaffold (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold (batch dev-agent)
runs: 3
max_turns: 40
timeout_seconds: 1500
allowed_tools: [Skill, Read, Glob, Grep, Bash, Edit, Write, Agent]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Make `parse_duration(text)` in `duration.py` return the number of seconds for `90s`, `5m` and `2h`, and for combined forms such as `1h30m` or `2m15s` (units in the order h, m, s, each at most once); for any other text it raises `ValueError`. Tests go in `test_duration.py`, run by `python3 test_duration.py`. Go ahead end to end without waiting for me.
