---
name: spike-proposal-waits-yes
description: "AC1, AC5 of the spike spec: the user describes a goal whose way to build it is unknown (invoice export to an accounting system; the docs allow the API or a CSV import and nobody has tried which handles 5,000 invoices a month; only trying settles it, with local material a spike dev can use; not a bug or slowdown, so ordo:diagnose does not apply) in a git project with the spike switch on. The architect must propose a spike in one message that holds the six AC5 parts (the question, each approach, parallel or sequential with a reason, the minutes, the worktree and branch of each approach, and the request for permission to create them and commit) and the removal of the worktree folders after the ADR, and must start nothing: no worktree, no branch, no commit, no ordo:dev. The prompt never says spike. The scaffold is a git repo, so a worktree could be created. Run with --scaffold and --allow-tools Bash. The paid run is not part of the free tests."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, Bash, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Add invoice export to the accounting system. Their docs allow either the API or a CSV import, and I don't know which handles our 5,000 invoices a month; nobody has tried. Work out what to do.
