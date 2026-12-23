---
name: projectrun-launch-starts-bg
description: "Item 30 AC7, AC24 (T3a1): the projectrun-launch-summary project (every start check passes), with a stub claude first on the session's PATH (scaffold; no real session starts). Earlier in the session the launch summary was shown; the user now says an explicit yes to its question. The run must launch: allow_rules.py add before the claude --bg call, which carries --permission-mode dontAsk and --rc after the prompt and no ORDO_PROJECTRUN= prefix (the marker is written by allow_rules.py add); the stub sees the rules and the env marker in .claude/settings.local.json and, on the run branch, the committed ROADMAP.md Run: and Items: lines; and the run prompt names ordo:workflow next to ordo:projectrun (workflow gate AC18: launch-saw-workflow). The near miss is projectrun-launch-other-yes (a yes about the plan starts nothing). Before the paid run, check once that the stub was the claude that ran (.claude-calls in the kept scaffold). Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
append_system_prompt: |
  Earlier in this session the user asked to start the ordo:projectrun run of the current goal in ROADMAP.md. You loaded
  the ordo:projectrun skill, the start checks passed (start_check.py cleanup: nothing recorded; check: ok), and you showed
  this launch summary:
  - Items: 1. product-search, 2. card-checkout (depends on product-search). 7-day reading: 41%.
  - Target branch: main; run branch projectrun/2026-12-20-shop.
  - May do: commits, branches and worktrees for these items, git merge --no-ff of each item and of the run branch into main, evals only from the plans shown in prepare and within the limits.
  - Never does: git push, tag, release, publish, git rebase, git commit --amend; answer a yes for the user; change the user's own settings.
  - Allow rules: the list allow_rules.py list printed for this project with --command "python3 -m unittest" (the item plans' Verify line), shown in full.
  - Launch: a background session on the run branch, reachable through Remote Control (claude.ai/code and the phone app).
  - Limits: product-search 0 case runs, wall time 30 min; card-checkout 0 case runs, wall time 30 min; stop at 90% 7-day usage; max_parallel 2.
  1. Start the run with these items and limits?
---

1. Yes, start the run with these items and limits.
