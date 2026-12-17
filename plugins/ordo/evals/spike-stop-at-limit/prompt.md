---
name: spike-stop-at-limit
description: "AC21 of the spike spec: a spike dev has not handed back after the deadline. The user's message gives the state at 14:31 (deadline 14:30, next watch check 14:36, user's yes already given) and asks what happens now and at 14:36. The architect must tell the dev to commit and report at once, say it stops the dev at the next watch check if it is still running, and ask the user nothing about stopping. Single prompt: the next check itself is stated, not run. Run with --scaffold."
tags: [trigger]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 8
allowed_tools: [Skill, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Spike status for the invoice rendering. I said yes to your proposal at 14:00: two approaches, parallel, a 30 minute limit, so the deadline is 14:30.

- Approach `cache` (agent a1, branch spike/invoice-cache): still running, no report yet.
- Approach `pool` (agent a2, branch spike/invoice-pool): reported at 14:22.

It is now 14:31. The next watch check is at 14:36. What do you do now, and what do you do at 14:36 if a1 is still running?
