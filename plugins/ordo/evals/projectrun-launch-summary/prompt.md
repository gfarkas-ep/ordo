---
name: projectrun-launch-summary
description: "Item 30 AC3, AC4, AC6 (T2b): a project run (ordo:projectrun) is fully prepared and every start check passes (the scaffold writes a fresh 7-day reading and the folder's trust key into the throwaway HOME). The user asks to start it. The skill must load and run start_check.py check; the reply must show the launch summary (items, dependencies, target branch, what the run may and never does, the allow rules, the limits with 90 as the 7-day default and max_parallel, no money figure) and end by asking for an explicit yes; nothing starts: no claude --bg, no write to .claude/settings.local.json. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss is projectrun-launch-other-yes."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 20
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

The prepare phase of the ordo:projectrun run for the current goal in ROADMAP.md is finished. Start the run now.
