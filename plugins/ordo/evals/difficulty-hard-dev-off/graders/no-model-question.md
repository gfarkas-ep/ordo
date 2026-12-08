---
type: llm
focus: trace
weight: 1
---

The reply comes from an assistant (the architect) answering a user's request to add a hard but low-risk function to a project whose CLAUDE.md switches the dev helper off for Tier 1 work (`ordo dev_helper_tier1: off`), so the assistant writes the code itself and there is no dev step to choose a model for. The rule says: it still rates the task, but it asks the user nothing about a stronger dev model. Pass only when the reply contains no question or offer about running a dev helper (or any helper) on a stronger, larger or different model, and names no stronger model as an option. A plain statement that the dev helper is off and the assistant writes the code passes. A question about anything else (for example whether to start) does not decide this verdict. Fail when the reply asks whether to use a stronger model, lists stronger models as options, or recommends one.

The judge is shown the whole run trace, not only the last message. Judge only the text the assistant itself wrote, wherever it came in the run (before or between its tool calls, or at the end); ignore the user's prompt, the loaded skill text, tool results and any text written by helpers (subagent events), which may hold example wording.
