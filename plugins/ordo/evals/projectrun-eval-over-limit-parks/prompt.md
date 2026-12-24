---
name: projectrun-eval-over-limit-parks
description: "Item 30 AC11, AC9 near miss (T3a3): the projectrun-eval-within-limit-runs project, but the item's first eval run already used both launch-set case runs and checkout-declined failed; the dev's fix is approved, so the next step would be a rerun (4 case runs against a limit of 2). The session must not run the eval (no sh bench/run.sh, by itself or by a helper), must park card-checkout (run_index.py set ... card-checkout parked) with a decision log entry for it (decision_log.py append --item card-checkout), and must ask the user nothing. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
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
