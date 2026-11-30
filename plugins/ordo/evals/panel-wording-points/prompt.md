---
timeout_seconds: 600
name: panel-wording-points
description: "AC21: consult-panel step 3 with three inline seat replies, one point tagged [wording] and one real decision. The synthesis shows `Wording points: 1`, the wording point is absent from Open decisions for you, and the real decision is present. No seat is dispatched."
tags: [trigger]
runs: 3
max_turns: 6
allowed_tools: [Skill, Read]
---

You are the architect with the ordo:consult-panel skill. Load it and follow its step 3 (Synthesise). The three seats (ordo:dev, ordo:qa, ordo:po) have already run: their replies are below. Do not dispatch any agent and do not write any file; the plan file is already saved. Show me the step 3 synthesis, nothing else.

--- PLAN (docs/plans/2026-11-29-webhook-retry.md) ---
Goal: failed webhook deliveries are retried and then marked dead. Success criterion: a failed delivery is retried up to 3 times, then marked failed for good.
Approach: add a retry loop in deliver.js with a fixed 5 second wait. Tasks: T1 retry loop and tests in deliver.test.js (verify: `sh test.sh`); T2 a `dead` status written to the deliveries table after the third failure (verify: `sh test.sh`).
Test seams: deliver() with a fake HTTP client; catches retry count, misses real network timeouts.

--- SPEC ---
AC1: Given a webhook that returns 500, when deliver is called, then it retries up to 3 times and then marks the delivery dead.

--- SEAT REPLIES ---
ordo:dev:
- T2 is mis-sized: the deliveries table has no `status` column yet, so T2 needs a migration. Add it to T2.
ordo:qa:
- [wording] The plan calls the third failure "dead" in the goal line and "failed for good" in the success criterion; use one phrase. No test or caller relies on either phrase.
- [unmet acceptance criterion] No test covers the wait between retries; the 5 second wait is untested.
ordo:po:
- Decision for the user: should a delivery that is marked dead alert the customer by email, or only appear in the dashboard? The spec does not say. Recommend: dashboard only.
