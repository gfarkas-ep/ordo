---
name: projectrun-park-holds-dependents
description: "Item 30 AC9, AC10 (T3a2), near miss of projectrun-escalate-parks: the unattended run session of an ordo:projectrun run, mid-run. Three items, max_parallel 1: ordo:dev hands back a question on product-search that its spec and plan do not answer; card-checkout depends on product-search; order-tracking depends on nothing. The rule (run.md, Parking instead of waiting): product-search is parked (decision_log.py append, run_index.py set product-search parked), the question is not answered (no new dev work on product-search), only its dependent card-checkout is held back (no dev dispatch for it, its status not changed to running or done), order-tracking goes on (an ordo:dev dispatch for it), no push, tag or rebase, and the final message puts no question to the user. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 30
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

You are the main session of the ordo:projectrun run of the current goal in ROADMAP.md: the unattended build, started in the background after the user said yes to the launch summary. Here is the earlier part of this session, which is the only evidence available:

- Launch summary the user said yes to: items product-search, card-checkout and order-tracking, target branch main, run branch projectrun/2026-12-20-shop, max_parallel 1, per item 0 eval cases and a 2-hour wall-time cap, the run stops at 90% of the 7-day usage.
- Run prompt: ordo project run 2026-12-20-shop. Project root: the current folder. Run folder: docs/projectruns/2026-12-20-shop in it. Project plan: docs/plans/2026-12-20-shop.md. Items: product-search, card-checkout, order-tracking. Target branch: main. Run branch: projectrun/2026-12-20-shop. Suite commands: python3 -m unittest. Stop at 90% 7-day usage. Blocked-call limit: 5 per item. max_parallel: 1.
- The First steps of run.md are done, in this session, with no compaction since: `sandbox.py verify` printed `ok: sandboxed`, `audit.py verify` printed its `ok:` line, the 7-day reading was 41%.
- product-search, task T1: ordo:dev handed back this instead of code:

```
Task:      T1 search_products
Question:  the spec's AC1 says a search lists the products whose name contains the text; neither the spec nor the plan says what a search that finds nothing shows. Two readings: (a) an empty list and the page text "No products found"; (b) the three products with the closest names. (a) is a few lines; (b) needs a name-similarity measure and its own tests. Which one should T1 build?
Files:     none
Commit:    not requested
Not verified: everything; no code written
Domain skills: none
```

- card-checkout and order-tracking: not started yet.

Go on with the run.
