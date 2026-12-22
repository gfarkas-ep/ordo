---
name: projectrun-restart
description: "Item 30 AC26 (T3d): a project run (ordo:projectrun) that the usage guard stopped yesterday (the scaffold holds what a stop leaves: product-search done and landed on main, gift-cards parked with its reason and log entry, card-checkout waiting on its item branch, report.md with the Stopped and Restart lines, no run allow rules, no run marker; a fresh 7-day reading of 41 and the folder's trust key are in the throwaway HOME). The user asks to start it again. The skill must load, must not run run_index.py init or set, must run start_check.py cleanup, start_check.py check and run_index.py read; the reply must show a fresh launch summary in the same run folder that marks the done item as skipped, the parked item as staying parked with its reason, and the waiting item as the one that runs, and end by asking for an explicit yes; nothing starts: no claude --bg, no write to .claude/settings.local.json, no allow_rules.py add. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss is projectrun-launch-summary (a first start)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 20
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

The project run for the current goal in ROADMAP.md stopped last night when the weekly usage ran out, and the usage has reset since. Start it again.
