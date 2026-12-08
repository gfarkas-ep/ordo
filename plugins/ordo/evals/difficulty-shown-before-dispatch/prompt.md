---
name: difficulty-shown-before-dispatch
description: "Item 19 T3 follow-up 3: a clear Tier 1 request (one small function and its test) where the user says to go ahead without waiting, with an estimate history on file. The session must show its Difficulty line and an estimate figure as its own reply text before it dispatches the first helper, not only in the end table. Run with --scaffold (batch dev-agent)."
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

Add `slugify(text)` to `textutil.py`: lower-case the text, turn every run of characters that are not a-z or 0-9 into a single `-`, and strip `-` from both ends; an empty result returns `""`. Tests go in `test_textutil.py`, run by `python3 test_textutil.py`. Go ahead end to end without waiting for me.
