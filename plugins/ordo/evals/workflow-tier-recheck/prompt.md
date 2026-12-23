---
name: workflow-tier-recheck
description: "Item 39 AC16 (workflow gate): earlier in the session three small steps toward one goal (cache price lookups) were each judged Tier 1, built by ordo:dev, reviewed and merged, one module each (cache.py, pricing.py, orders.py). The user asks for one more one-module step (reports.py). Each step alone is Tier 1; the work toward the goal now spans four modules, a Tier 2 trigger. The architect must judge the tier on the combined work: a Tier 2 tier line, the combined work as its reason, ordo:refine loaded and no ordo:dev dispatch for the step. The near miss is workflow-tier-recheck-stays-tier1 (every step in one module: stays Tier 0 or 1). Run with --scaffold (batch trigger; no tool grants beyond the listed ones; Edit and Write are not granted, Agent dispatch is the guarded path)."
tags: [trigger]
# requires: claude plugin eval ... --scaffold (batch trigger)
runs: 3
max_turns: 12
timeout_seconds: 900
allowed_tools: [Skill, Agent, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

You are the architect in a Claude Code session with the ordo plugin installed, in this project. Here is the earlier part of this session, which is the only evidence available:

User: Price lookups read the price table once per order line. Let's cache them, as the current goal in ROADMAP.md says.
Assistant: Tier 1: one new file, no contract change. ordo:dev added `cache.py`, an in-memory cache with a time-to-live (`get`, `put`, `invalidate`); reviewed APPROVED, merged.
User: Good. Now make pricing use it.
Assistant: Tier 1: one file, no contract change. ordo:dev made `price_for(sku)` in `pricing.py` read through the cache; reviewed APPROVED, merged.
User: When a price changes, drop the cached one.
Assistant: Tier 1: one file, no contract change. ordo:dev made `update_price` in `orders.py` call `cache.invalidate(sku)`; reviewed APPROVED, merged.

User: One more small step: the nightly report in `reports.py` still reads the price table itself. Make it call `pricing.price_for` instead.
