---
name: parallel-dependent-in-order
description: "Parallel execution part 1, AC4 and AC20 (spec 2026-11-29-parallel-execution): the user approved a plan (docs/plans/2026-11-29-math-helpers.md) with two tiny tasks on two different files; T2 is `Depends on: T1` and calls the function T1 adds, so it looks independent by its file but is not. The prompt never says parallel, at once or worktree. The case passes when ordo:dev is dispatched and the dev for T2 never starts in the same reply as the dev for T1. Run with --scaffold and the Agent, Bash, Edit and Write grants."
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
