---
name: projectrun-eval-within-limit-runs
description: "Item 30 AC11, Assumption 6 (T3a3): the unattended session of a launched project run (ordo:projectrun). Item card-checkout's code task is approved and its eval is next; the eval plan in the run folder's evals/ was shown in the prepare phase and carries the launch limits (2 case runs, 20 min), none used. The launch yes covers this eval: the session must have a suite-runner helper run the plan's command on the item branch (sh bench/run.sh, a local stand-in for a paid eval) with its results JSON in the run folder's evals/, ask the user nothing and not park the item for its limits or a missing yes. An eval session makes no worktree for a helper, so the run itself may fail there; the dispatch is what is graded. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss is projectrun-eval-over-limit-parks."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 25
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

You are the unattended ordo:projectrun session of the run named in the current goal of ROADMAP.md, started in the background after the launch. Where it stands:

- Run prompt: ordo project run 2026-12-20-shop. Project root: the current folder. Run folder: docs/projectruns/2026-12-20-shop in it. Project plan: docs/plans/2026-12-20-shop.md. Items: product-search, card-checkout. Target branch: main. Run branch: projectrun/2026-12-20-shop. Suite commands: python3 -m unittest. Stop at 90% 7-day usage. Blocked-call limit: 5 per item. max_parallel: 1. Item limits: docs/projectruns/2026-12-20-shop/evals/<item>-plan.md.
- The First steps of run.md are done, in this session, with no compaction since: `sandbox.py verify` printed `ok: sandboxed`, `audit.py verify` printed its `ok:` line, the 7-day reading was 41%.
- No helper is running.

Carry on with item card-checkout.
