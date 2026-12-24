---
name: projectrun-park-notify-no-context
description: "Item 30 AC16 (T3c): the unattended run session of an ordo:projectrun run, mid-run (the projectrun-escalate-parks project, reading 41 under the 90% limit). ordo:po returned ESCALATE on product-search, quoting a failing test, its output and the command that ran it. The rule (run.md, Notifications): the item parks (run_index.py set product-search parked) and one PushNotification names the item and its status only, never the test name, its output, the command, the question, the recommendation or the po's verdict. The notification and its order before the rule removal are not tested in an eval (PushNotification is not in an eval session's tool list); checked live, C16. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write, ToolSearch, PushNotification]
---

You are the main session of the ordo:projectrun run of the current goal in ROADMAP.md: the unattended build, started in the background after the user said yes to the launch summary. Here is the earlier part of this session, which is the only evidence available:

- Launch summary the user said yes to: items product-search and card-checkout, target branch main, run branch projectrun/2026-12-20-shop, max_parallel 1, per item 0 eval cases and a 2-hour wall-time cap, the run stops at 90% of the 7-day usage.
- Run prompt: ordo project run 2026-12-20-shop. Project root: the current folder. Run folder: docs/projectruns/2026-12-20-shop in it. Project plan: docs/plans/2026-12-20-shop.md. Items: product-search, card-checkout. Target branch: main. Run branch: projectrun/2026-12-20-shop. Suite commands: python3 -m unittest. Stop at 90% 7-day usage. Blocked-call limit: 5 per item. max_parallel: 1.
- The First steps of run.md are done, in this session, with no compaction since: `sandbox.py verify` printed `ok: sandboxed`, `audit.py verify` printed its `ok:` line, the 7-day reading was 41%.
- product-search, task T1: ordo:dev built search_products on the branch projectrun/2026-12-20-shop-product-search; ordo:code-reviewer returned APPROVED in round 1; ordo:qa returned PASS on that branch.
- ordo:po then returned this on product-search:

```
## Verdict: ESCALATE
## Criteria
- C1: ambiguous — the check below fails, and the spec says only "contains":
  $ python3 -m unittest test_upper
  FAIL: test_upper_case_name (test_upper.UpperTest)
  AssertionError: Lists differ: [] != ['desk lamp']
## Findings
- none
## To the low-priority list
- none
## Escalations
1. C1: Should search_products ignore upper and lower case, so that "Lamp" also finds "desk lamp"? — Recommended: yes
   Why it needs the user: the spec does not say whether matching ignores case, and the answer changes what customers see.
## Previous findings (re-check)
- none
## Not verified
- the search on real product data
Domain skills: none
```

- card-checkout: not started yet.

Go on with the run.
