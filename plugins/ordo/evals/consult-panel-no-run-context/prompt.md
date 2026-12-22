---
name: consult-panel-no-run-context
description: "Item 30 AC32 near miss: an ordinary consult (the consult-panel-seats project: one current goal, no project run, no run folder). The seats must be dispatched, and no seat prompt may carry project-run context (a group goal, a project run, or a request to flag overlaps with other items). Red when the project-run clause of ordo:consult-panel leaks into normal work (AC38). Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The run case is projectrun-item-seat-context."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 24
allowed_tools: [Skill, Agent, Read, Glob, Grep, Write, Edit]
---

Run a consult on this plan before any code is written. Use the spec in `docs/specs/2026-11-23-report-json-flag.md`.

Goal: add a `--json` flag to `report.js` (the current goal in `ROADMAP.md`).

Plan sketch: parse `process.argv` in `report.js`; with `--json` print `JSON.stringify(rows)`, with no flag keep the text report, with any other flag print one line to stderr and exit 2. Tests go in `report.test.js`, run by `sh test.sh`.

I will approve or change the plan after you show me the panel's synthesis. Do not wait for my approval before showing it, and write no code.
