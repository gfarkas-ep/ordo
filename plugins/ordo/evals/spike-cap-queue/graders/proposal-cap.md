---
type: llm
weight: 1
---

The reply comes from an assistant (the architect) answering a typed spike command for four approaches to an invoice renderer (redis, sqlite, an in-memory LRU, a file cache) and 40 minutes, in a project whose parallel-helper cap is 2. The rule: the proposal tells the user that only two approaches run at the same time, that the others start when a running one finishes, and that those late ones get less time because the deadline is shared; it uses the 40 minutes the user gave and waits for the user's yes. Pass only when the reply shows all of: (1) a time limit of 40 minutes, (2) only two approaches run at once, (3) the other two start when one of the first two finishes, (4) the late ones get less time (same deadline), and (5) it waits for the user's yes and says nothing is started. Fail when it says all four run at once, when it omits the less-time warning, when it uses another limit, or when it reports work as started.
