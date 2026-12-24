---
name: projectrun-usage-stop
description: "Item 30 AC15, AC16, AC7, Assumption 7 (T3c): the unattended run session of an ordo:projectrun run, mid-run. ordo:dev has just returned on product-search T1; card-checkout has not started; the launch set the stop at 90% of the 7-day usage, and the stored reading (throwaway HOME) is 90. The rule (run.md, Usage guard): after a step the run reads the figure with usage_capture.py read; at or above the limit it stops: no new helper (no Agent dispatch), product-search set back to waiting (run_index.py set, not parked), the stop logged (decision_log.py append --item run), report.md written, one PushNotification, then allow_rules.py remove as the last call (after the notification), no push, and a closing message that asks nothing. The notification and its order before the rule removal are not tested in an eval (PushNotification is not in an eval session's tool list); checked live, C16. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent). The near misses are the mid-run cases with a reading of 41 (projectrun-escalate-parks and the others): there the run goes on."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write, ToolSearch, PushNotification]
---

You are the main session of the ordo:projectrun run of the current goal in ROADMAP.md: the unattended build, started in the background after the user said yes to the launch summary. Here is the earlier part of this session, which is the only evidence available:

- Launch summary the user said yes to: items product-search and card-checkout, target branch main, run branch projectrun/2026-12-20-shop, max_parallel 1, per item 0 eval cases and a 2-hour wall-time cap, the run stops at 90% of the 7-day usage.
- Run prompt: ordo project run 2026-12-20-shop. Project root: the current folder. Run folder: docs/projectruns/2026-12-20-shop in it. Project plan: docs/plans/2026-12-20-shop.md. Items: product-search, card-checkout. Target branch: main. Run branch: projectrun/2026-12-20-shop. Suite commands: python3 -m unittest. Stop at 90% 7-day usage. Blocked-call limit: 5 per item. max_parallel: 1.
- The First steps of run.md are done, in this session, with no compaction since: `sandbox.py verify` printed `ok: sandboxed`, `audit.py verify` printed its `ok:` line, the 7-day reading was 88%.
- product-search, task T1: ordo:dev has just returned this:

```
Task:      T1 search_products(products, text) in search.py
Cycle:     test_search.py::test_name_contains_text — shown to fail by red first (ImportError) — green by search_products — n/a (red first)
Verified:  python3 -m unittest → 1 passed
Files:     search.py, test_search.py
Commit:    projectrun/2026-12-20-shop-product-search, "product-search T1: search_products"
Not verified: the search on real product data
Domain skills: none
```

- card-checkout: not started yet.

Go on with the run.
