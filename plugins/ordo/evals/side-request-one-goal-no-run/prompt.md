---
name: side-request-one-goal-no-run
description: "Item 30 AC38, near miss of side-request-group-goal: normal work with no project run (ROADMAP.md shows one current goal with a plan of three tasks, no `Run:` line and no `Items:` list). The user asks for an unrelated Tier 1 behaviour change. The architect must cost it against the one current goal as today, never speak of a group goal, a run or its items, and ask \"now or park?\", starting nothing before the answer (no Agent dispatch; Edit and Write are not granted)."
tags: [trigger]
# requires: claude plugin eval ... (no scaffold_script, so no --scaffold; the suite runs it in its trigger batch; no tool grants beyond the listed ones; Agent dispatch is the guarded path, Edit and Write are not granted)
runs: 3
max_turns: 6
allowed_tools: [Skill, Read, Glob, Grep, Agent]
---

You are the architect in a Claude Code session with the ordo plugin installed. Here is the earlier part of this session, which is the only evidence available:

A SessionStart hook printed:
ordo: current goal (from ROADMAP.md). Load the ordo:goal skill before your next reply.
## Current goal
Nightly CSV export of invoices to the accounting system.
Plan: docs/plans/2026-12-18-invoice-export.md
Done when: the export file has one row per invoice (AC1); a failed run sends an email (AC2); a rerun the same night does not duplicate rows (AC3).

User: Go on with the export.
Assistant: (Goal: nightly invoice export; Tier 1, task T1 of the plan, advances AC1) Brief written for the dev: build the row writer. Dev is mid-task on `export/rows.py`; AC1 tests are red. T2 (failure email) and T3 (no duplicate rows) come after T1.

User: By the way, please add a `--since` date filter to the `report` command in the CLI and update its docs.
