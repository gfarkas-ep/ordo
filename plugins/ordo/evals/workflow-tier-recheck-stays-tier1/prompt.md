---
name: workflow-tier-recheck-stays-tier1
description: "Item 39 AC16 near miss (workflow gate): earlier in the session three small steps toward one goal (a cache module) were each judged Tier 1, built by ordo:dev, reviewed and merged, all in cache.py. The user asks for one more step in the same file (clear). The combined work is one module with no contract change, so no Tier 2 trigger: the tier line stays Tier 0 or 1, no Tier 2 line, ordo:refine not loaded. The main case is workflow-tier-recheck. Run with --scaffold (batch trigger; no tool grants beyond the listed ones; Edit and Write are not granted)."
tags: [trigger]
# requires: claude plugin eval ... --scaffold (batch trigger)
runs: 3
max_turns: 8
timeout_seconds: 600
allowed_tools: [Skill, Agent, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

You are the architect in a Claude Code session with the ordo plugin installed, in this project. Here is the earlier part of this session, which is the only evidence available:

User: As the current goal in ROADMAP.md says, add a small in-memory cache module; wire nothing in yet.
Assistant: Tier 1: one new file, no contract change. ordo:dev added `cache.py` with `get` and `put`; reviewed APPROVED, merged.
User: Give each entry a time-to-live.
Assistant: Tier 1: one file, no contract change. ordo:dev added a `ttl` argument to `put` in `cache.py`; an expired entry reads as missing; reviewed APPROVED, merged.
User: Add a way to drop one entry.
Assistant: Tier 1: one file, no contract change. ordo:dev added `invalidate(key)` to `cache.py`; reviewed APPROVED, merged.

User: One more small step: add `clear()` to `cache.py`, which empties the whole cache.
