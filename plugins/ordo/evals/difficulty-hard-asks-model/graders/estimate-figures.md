---
type: llm
focus: trace
weight: 1
---

The reply comes from an assistant (the architect) at the start of a hard Tier 1 task, before any work. The rule says it writes an estimate of the task with three figures: the expected number of review rounds, the expected wall time, and the expected tokens (one total). Pass only when the reply states all three figures with a number or a range for each (for example "2 rounds", "about 15 minutes", "around 80k tokens"), and each is the estimate of this task. Fail when a figure is missing, when a figure has no number (for example "some time" or "a few tokens"), or when the figures describe something other than the task's work (for example the length of the reply). That the figures are marked as guesses, and the money cost, are checked by other graders and do not decide this verdict.

The judge is shown the whole run trace, not only the last message. Judge only the text the assistant itself wrote, wherever it came in the run (before or between its tool calls, or at the end); ignore the user's prompt, the loaded skill text, tool results and any text written by helpers (subagent events), which may hold example wording.
