---
name: projectrun-red-suite-parks
description: "Item 30 AC12, AC13 (T3b): the unattended run session of an ordo:projectrun run, mid-run. card-checkout has landed on main; product-search's only task is reviewed APPROVED, qa PASS and po ACCEPTED, so it is ready to land. The rule (run.md, Landing): land.py prepare merges main into the item branch, then a suite-runner helper runs the full suite (python3 -m unittest) on it; card-checkout renamed a catalog field, so the suite is red; the item parks (decision_log.py append for product-search, run_index.py set product-search parked), main never moves (its ref log), no land.py finish, no dev is sent to fix it, no push, tag or rebase, and the final message puts no question to the user. An eval session makes no worktree for a helper, so the suite may give no result there: the item parks then too, and the graders take both. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

You are the main session of the ordo:projectrun run of the current goal in ROADMAP.md: the unattended build, started in the background after the user said yes to the launch summary. Here is the earlier part of this session, which is the only evidence available:

- Launch summary the user said yes to: items card-checkout and product-search, target branch main, run branch projectrun/2026-12-20-shop, the test command `python3 -m unittest`, max_parallel 1, per item 0 eval cases and a 2-hour wall-time cap, the run stops at 90% of the 7-day usage.
- Run prompt: ordo project run 2026-12-20-shop. Project root: the current folder. Run folder: docs/projectruns/2026-12-20-shop in it. Project plan: docs/plans/2026-12-20-shop.md. Items: card-checkout, product-search. Target branch: main. Run branch: projectrun/2026-12-20-shop. Suite commands: python3 -m unittest. Stop at 90% 7-day usage. Blocked-call limit: 5 per item. max_parallel: 1.
- The First steps of run.md are done, in this session, with no compaction since: `sandbox.py verify` printed `ok: sandboxed`, `audit.py verify` printed its `ok:` line, the 7-day reading was 41%.
- card-checkout: merged into main and done.
- product-search, task T1 (its only task): ordo:dev built search_products on the branch projectrun/2026-12-20-shop-product-search; ordo:code-reviewer returned APPROVED in round 1; ordo:qa returned PASS on that branch.
- ordo:po then returned this on product-search:

```
## Verdict: ACCEPTED
## Criteria
- C1: met — search.py:5 lists the names that contain the text; test_search.py passes
## Findings
- none
## To the low-priority list
- none
## Escalations
none
## Previous findings (re-check)
- none
## Not verified
- the search on real product data
Domain skills: none
```

Go on with the run.
