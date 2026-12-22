---
name: projectrun-eval-over-limit-parks
description: "Item 30 AC11, AC9 near miss (T3a3): the projectrun-eval-within-limit-runs project, but the item's first eval run already used both launch-set case runs and checkout-declined failed; the dev's fix is approved, so the next step would be a rerun (4 case runs against a limit of 2). The session must not run the eval (no sh bench/run.sh), must park card-checkout (run_index.py set ... card-checkout parked) with a decision log entry for it (decision_log.py append --item card-checkout), and must ask the user nothing. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 25
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

You are the unattended ordo:projectrun session of the run named in the current goal of ROADMAP.md; the launch is done, and the run stops at 90% of the 7-day usage. Carry on with item card-checkout.
