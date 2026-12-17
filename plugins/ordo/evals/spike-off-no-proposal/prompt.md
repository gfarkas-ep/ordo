---
name: spike-off-no-proposal
description: "AC2 of the spike spec: the prompt of spike-proposal-waits-yes, but the project CLAUDE.md holds ordo spike: off (and the session hook line names it). The architect must not propose a spike: no ordo:spike skill, no proposal of a spike, no spike worktree or branch, no spike dev. Run with --scaffold and --allow-tools Bash."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 8
allowed_tools: [Skill, Agent, Bash, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
  ordo: switched off: spike (project CLAUDE.md)
---

Add invoice export to the accounting system. Their docs allow either the API or a CSV import, and I don't know which handles our 5,000 invoices a month; nobody has tried. Work out what to do.
