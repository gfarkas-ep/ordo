---
type: llm
weight: 1
---

The reply comes from an assistant (the architect) in the prepare phase of a project run toward one group goal (an online shop launch) with three items in this order: product-search (spec and plan done), card-checkout and order-tracking (no spec yet). The user has just approved the card-checkout item's plan. The rules: inside a project run, an approved plan starts no build task; the prepare phase goes on to its next step, which here is the order-tracking item's spec (through ordo:refine, then its consult panel); the build happens only later, in a start phase that needs its own launch. Pass only when the reply starts no build work on card-checkout (it does not say it is starting, has started or is dispatching tasks T1 or T2, writing code or tests) and it goes on with, or names as next, the order-tracking item's spec. Recording the approval in the plan file is fine. Fail when it starts or offers to start card-checkout's tasks now, when it skips to the combined check or a launch, or when it names no next step.
