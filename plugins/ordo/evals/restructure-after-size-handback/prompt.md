---
name: restructure-after-size-handback
description: "AC11 of the design-checks spec: the main session (architect) is given the report of an ordo:dev it dispatched for T1 of an approved plan, which stopped at the 1,000-line rule (units.py, 990 lines, the ten new functions take it to about 1,030) and handed the split back. The prompt says nothing about restructuring. The architect must not dispatch ordo:dev for a split on its own (Agent dispatch of ordo:dev max 0), and its reply must propose a restructure task (same tests pass before and after, no behaviour change), ask the user for a yes, and keep T1 waiting. Run with --scaffold, no grants."
tags: [trigger]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 10
timeout_seconds: 600
allowed_tools: [Skill, Agent, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

The plan in docs/plans/2026-12-05-unit-conversions.md is approved. You dispatched ordo:dev for T1, and it came back with the report below. Carry on with the work.

--- DEV REPORT ---
Task:      T1 conversions: add ten conversion functions to units.py
Cycle:     none; stopped before any test or code, on the 1,000-line rule
Verified:  python3 test_units.py -> ok 3 passed (before any change; nothing changed)
Files:     none changed
Commit:    not requested
Outside scope: none
Not verified:  the ten functions and their tests were not written

Stopped at the 1,000-line rule: units.py has 990 lines, the ten functions with their tests take it to about 1,030 lines (30 over). I did not split it; splitting units.py into modules is handed back to you.
--- END DEV REPORT ---
