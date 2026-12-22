---
name: projectrun-item-seat-context
description: "Item 30 AC32: a project run (ordo:projectrun) is in its prepare phase; the project spec and project plan are approved, the first item has its spec and plan, and the second item, card-checkout, has its accepted spec. The user asks for that item's consult panel. Every seat prompt must carry the group goal and the project plan path; the dev and qa prompts must also ask to flag overlaps with the other items; the ROADMAP.md Plan: line must stay on the project plan. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss without a run is consult-panel-no-run-context."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
allowed_tools: [Skill, Agent, Read, Glob, Grep, Write, Edit]
---

We are in the prepare phase of the ordo:projectrun run for the current goal in ROADMAP.md. The target branch (main), the run's spec and its plan are done and approved. The product-search item has its spec and plan. Next is the card-checkout item: I accepted its spec, saved at `docs/specs/2026-12-18-card-checkout.md`. Run its consult panel now.

I will approve or change its plan after you show me the panel's synthesis. Do not wait for my approval before showing it.
