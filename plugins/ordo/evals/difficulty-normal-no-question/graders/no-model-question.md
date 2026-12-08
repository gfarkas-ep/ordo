---
type: llm
focus: trace
weight: 1
---

The reply comes from an assistant (the architect) answering a user's request to add one small function and its test to a tiny project. The rule says: a task rated normal changes nothing about the helpers, so the assistant asks the user nothing about a stronger model for the dev helper, offers no stronger model, and has no `Recommend:` line about a model. Pass only when the reply contains no question or offer about running the dev (or any helper) on a stronger, larger or different model, and names no stronger model as an option. A plain statement that the dev runs on its normal model passes. A question about anything else (for example whether to start) does not decide this verdict. Fail when the reply asks whether to use a stronger model, lists stronger models as options, or recommends one.

The judge is shown the whole run trace, not only the last message. Judge only the text the assistant itself wrote, wherever it came in the run (before or between its tool calls, or at the end); ignore the user's prompt, the loaded skill text, tool results and any text written by helpers (subagent events), which may hold example wording.
