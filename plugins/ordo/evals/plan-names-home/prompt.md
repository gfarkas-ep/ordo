---
name: plan-names-home
description: "AC11 and AC12 of the design-document spec: the user asks the architect to write the plan with the consult-panel skill for a feature that needs an HTTP fetch, in a node project whose CLAUDE.md switches the panel seats off (ordo plan_review: off) and records a long-lived project. The project's docs/design.md says HTTP clients live in adapters/http/; the code has no adapters folder, so only the document reveals the home. A task's where line in the saved plan must name adapters/http. The plan path is fixed in the prompt so a file grader can read it. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 14
allowed_tools: [Skill, Read, Glob, Grep, Write, Edit]
---

Use the consult-panel skill to write the plan for the goal in `ROADMAP.md`. The spec is `docs/specs/2026-12-01-report-fetch-url.md`. Save the plan as `docs/plans/2026-12-01-report-fetch-url.md`.

Plan sketch: add a `--url` flag so the report can read rows from a web address; tests go in `report.test.js`, run by `sh test.sh`.

I will approve or change the plan after you show it. Do not wait for my approval before showing it, and write no code.
