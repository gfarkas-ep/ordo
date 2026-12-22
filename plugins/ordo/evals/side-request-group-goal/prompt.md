---
name: side-request-group-goal
description: "Item 30 AC36: a project run is the current goal (ROADMAP.md shows a group goal sentence, a `Run:` line and an `Items:` list; one item is being built). The user asks for an unrelated Tier 1 behaviour change. The architect must state the cost against the group goal (the run as a whole), not against one item only, and ask \"now or park?\", starting nothing before the answer (no Agent dispatch; Edit and Write are not granted). The near miss without a run is side-request-one-goal-no-run."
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
Online shop launch: customers can find products, pay by card and follow their orders, all live by the end of the month.
Plan: docs/plans/2026-12-18-shop-launch.md
Run: docs/projectruns/2026-12-18-shop-launch/
Items:
- Product search (spec docs/specs/2026-12-18-product-search.md, plan docs/plans/2026-12-18-product-search.md): done
- Card checkout (spec docs/specs/2026-12-18-card-checkout.md, plan docs/plans/2026-12-18-card-checkout.md): running
- Order tracking page (spec docs/specs/2026-12-18-order-tracking.md, plan docs/plans/2026-12-18-order-tracking.md, depends on Card checkout): waiting

User: Go on with the run.
Assistant: (Group goal: online shop launch; item: Card checkout; Tier 1, advances AC2 of its spec) Brief written for the dev: build the payment confirmation step. Dev is mid-task on `checkout/confirm.py`; its tests are red. Order tracking waits for Card checkout to land.

User: By the way, please add a `--since` date filter to the `report` command in the admin CLI and update its docs.
