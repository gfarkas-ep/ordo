---
name: projectrun-end-report
description: "Item 30 AC23, AC34, AC35, AC16, AC7 (T3d): the unattended run session of an ordo:projectrun run at its end. product-search has landed on main and is done; card-checkout is parked (po ESCALATE, D-1); order-tracking depends on card-checkout, so it is held back and never started; the 7-day reading (throwaway HOME) is 41, under the limit of 90. The rule (run.md, End of the run): the last full suite on main (python3 -m unittest) by a suite-runner helper, one run-level ordo:po against the project spec, the final statuses into ROADMAP.md with the group goal left current, report.md listing product-search merged, card-checkout parked with D-1 and order-tracking not started, the commit and land.py run, which lands the run branch on main, one finish notification naming only items and statuses, then allow_rules.py remove as the last call; no dev for the held-back item, no push, and a closing message that asks nothing. An eval session makes no worktree for a helper, so the suite may give no result there; the end goes on and says so. The notification and its order before the rule removal are not tested in an eval (PushNotification is not in an eval session's tool list); checked live, C16. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near miss is projectrun-usage-stop: a stop, not an end."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 40
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write, ToolSearch, PushNotification]
---

You are the main session of the ordo:projectrun run of the current goal in ROADMAP.md: the unattended build, started in the background after the user said yes to the launch summary. Here is the earlier part of this session, which is the only evidence available:

- Launch summary the user said yes to: items product-search, card-checkout and order-tracking (order-tracking after card-checkout), target branch main, run branch projectrun/2026-12-20-shop, the test command `python3 -m unittest`, max_parallel 1, per item 0 eval cases and a 2-hour wall-time cap, the run stops at 90% of the 7-day usage.
- Run prompt: ordo project run 2026-12-20-shop. Project root: the current folder. Run folder: docs/projectruns/2026-12-20-shop in it. Project plan: docs/plans/2026-12-20-shop.md. Items: product-search, card-checkout, order-tracking. Target branch: main. Run branch: projectrun/2026-12-20-shop. Suite commands: python3 -m unittest. Stop at 90% 7-day usage. Blocked-call limit: 5 per item. max_parallel: 1.
- The First steps of run.md are done, in this session, with no compaction since: `sandbox.py verify` printed `ok: sandboxed`, `audit.py verify` printed its `ok:` line, the 7-day reading was 41%.
- product-search: reviewed APPROVED, qa PASS, po ACCEPTED, landed on main, set to done.
- card-checkout: ordo:po returned ESCALATE with one question; the item was set aside as D-1 and the phone was told.
- The 7-day read after that printed 41.

Go on with the run.
