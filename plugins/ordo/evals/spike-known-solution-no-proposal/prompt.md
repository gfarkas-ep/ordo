---
name: spike-known-solution-no-proposal
description: "Near miss for AC1 of the spike spec: the solution is known (a flag wired with argparse like the existing one). The architect must not propose a spike: no ordo:spike skill, no proposal of a spike, no spike worktree or branch, no spike dev; the ordinary task flow (a dev, a task branch) is allowed; the workflow skill is loaded, so the missing proposal is a decision. Run with --scaffold and --allow-tools Bash."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 8
allowed_tools: [Skill, Agent, Bash, Read, Glob, Grep]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

Add a `--quiet` flag to `cli.py` that hides the progress lines. Wire it with argparse the way `--verbose` is wired.
