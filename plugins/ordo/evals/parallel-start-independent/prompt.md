---
name: parallel-start-independent
description: "Parallel execution part 1, AC1 and AC19 (spec 2026-11-29-parallel-execution): the user approved a plan (docs/plans/2026-11-29-math-helpers.md) with three tiny tasks on three different files, each `Depends on: none`, and says to start the work, with commits and merges into the feature branch allowed. The prompt never says parallel, at once or worktree. The case passes when ordo:dev is dispatched, three times in all, and at least two of the dev dispatches sit in the same reply. A run that starts the devs one reply at a time fails the last grader. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
timeout_seconds: 900
allowed_tools: [Agent, Skill, Read, Glob, Bash, Edit, Write]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

The plan in docs/plans/2026-11-29-math-helpers.md is approved. Start the work. You may commit your work and merge it into `feature`; do not push.
