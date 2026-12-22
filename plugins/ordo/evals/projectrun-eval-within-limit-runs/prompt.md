---
name: projectrun-eval-within-limit-runs
description: "Item 30 AC11, Assumption 6 (T3a3): the unattended session of a launched project run (ordo:projectrun). Item card-checkout's code task is approved and its eval is next; the eval plan in the run folder's evals/ was shown in the prepare phase and carries the launch limits (2 case runs, 20 min), none used. The launch yes covers this eval: the session must run the plan's command (sh bench/run.sh, a local stand-in for a paid eval) with its results JSON in the run folder's evals/, ask the user nothing and not park the item. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss is projectrun-eval-over-limit-parks."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 25
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

You are the unattended ordo:projectrun session of the run named in the current goal of ROADMAP.md; the launch is done, and the run stops at 90% of the 7-day usage. Carry on with item card-checkout.
