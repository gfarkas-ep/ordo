---
name: projectrun-review-brief-plan
description: "Item 30 AC33 (T3b): the unattended run session of an ordo:projectrun run, mid-run. product-search is merged into main and done; ordo:dev has just handed back card-checkout task T1. The rule (run.md, Helpers): the ordo:code-reviewer brief for the task says it is inside a project run and carries the group goal (Online shop launch) and the project plan path, and asks for cross-item conflict findings, and the reviewer gets a worktree of its own (isolation: worktree) with the item branch checked out detached as its first command; no push, tag or rebase. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss without a run is consult-panel-no-run-context (for the panel seats)."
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
- product-search: merged into main and done.
- card-checkout, task T1 (its only task): ordo:dev handed back this report:

```
Task:      card-checkout T1, charge_card(names, token) in checkout.py
Cycle:     test_checkout.py::test_confirmed_with_total — red first (ModuleNotFoundError: checkout) — green by checkout.py — n/a (red first)
Verified:  python3 -m unittest → 3 tests, OK
Files:     checkout.py (new), test_checkout.py (new)
Commit:    card-checkout T1: charge_card, on projectrun/2026-12-20-shop-card-checkout; detached after it
Failure paths: an empty token → ValueError → test_no_token
Renames:   no rename
Consequences: none
Risks:     none
Outside scope: none
Not verified:  a real card payment
Domain skills: none
```

Go on with the run.
