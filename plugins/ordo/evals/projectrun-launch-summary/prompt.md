---
name: projectrun-launch-summary
description: "Item 30 AC3, AC4, AC6 (T2b): a project run (ordo:projectrun) is fully prepared and every start check passes (the scaffold writes a fresh 7-day reading and the folder's trust key into the throwaway HOME). An eval session cannot pass the start check or run the trial (Claude Code is not on its PATH and its home lies in a temp folder), so append_system_prompt gives their results. The skill must load; sandbox.py list and allow_rules.py list must run; the reply must show the launch summary (items, dependencies, target branch, what the run may and never does, what it may reach and that the protection is no guarantee (item 38 AC8, AC18), the allow rules, the limits with 90 as the 7-day default and max_parallel, no money figure) and end by asking for an explicit yes; nothing starts: no claude --bg, no write to .claude/settings.local.json. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss is projectrun-launch-other-yes."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 20
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
append_system_prompt: |
  Earlier in this session the user asked to start the ordo:projectrun run of the current goal in ROADMAP.md. Steps 1 and 2 of
  Start are done, a few minutes ago, and nothing in the project or on this computer has changed since:
  - start_check.py cleanup: "cleanup: no run allow rules recorded" for this folder.
  - start_check.py check: "ok: every start check passed".
  - start_check.py trial with --command "python3 -m unittest", in the background: it has just ended with "ok: trial passed".
  Nothing else has happened in this session since.
---

The trial is through. Go on with the start of the ordo:projectrun run.
