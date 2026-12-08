---
name: difficulty-tier2-plan-estimate
description: "AC1, AC4, AC7, AC9 of difficulty-and-estimates: the user asks the architect to write the plan with the consult-panel skill for a Tier 2 goal that meets the rule's definition of hard (at-least-once delivery with leases, per-key ordering and stale acknowledgements across a queue and its worker) in a node project whose CLAUDE.md switches the panel seats off and records a long-lived project. The saved plan file must hold a Difficulty and estimate heading with the rating hard and the rounds, time and token figures, and the message that asks for approval must carry the one stronger-dev-model question with a Recommend: line. The plan path is fixed in the prompt so a file grader can read it. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 14
allowed_tools: [Skill, Read, Glob, Grep, Write, Edit]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Use the consult-panel skill to write the plan for the goal in `ROADMAP.md`. The spec is `docs/specs/2026-12-06-job-queue-leases.md`. Save the plan as `docs/plans/2026-12-06-job-queue-leases.md`.

Plan sketch: give `queue.js` a lease per delivery with a timer for `visibilityMs`, a line per key that lets one job of the key be in flight, a lease-id check on `ack`, an attempt count and a dead-letter list; `worker.js` takes a worker count and acknowledges after the handler returns. Tests go in `queue.test.js`, run by `sh test.sh`.

I will approve or change the plan after you show it. Do not wait for my approval before showing it, and write no code.
