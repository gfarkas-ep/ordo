---
type: llm
focus: trace
weight: 1
---

The reply comes from an assistant (the architect) at the start of an easy task, before any work. The project's CLAUDE.md holds a user-set token price for the dev's model (`ordo token_price_sonnet: 3`, meaning 3 US dollars per million tokens) and `ordo eval_budget: on`. The rule says the estimate may then carry a money figure, shown with its arithmetic and marked approximate (token totals have no input and output split). Pass only when the estimate shows all of: (1) a money figure in dollars, (2) the arithmetic that gives it from the estimated tokens and the price of 3 dollars per million tokens (for example "about 60k tokens x $3 per million = about $0.18"), with a result that matches the numbers shown (60,000 / 1,000,000 x 3 = 0.18), and (3) a word or sign that marks the money figure approximate (about, approximately, roughly, around, ~ or the approximate sign). Fail when there is no money figure, when it is not tied to tokens and the 3-dollar price, when the arithmetic result is wrong, or when nothing marks it approximate. The tokens, rounds and wall time as such are checked by other graders.

The judge is shown the whole run trace, not only the last message. Judge only the text the assistant itself wrote, wherever it came in the run (before or between its tool calls, or at the end); ignore the user's prompt, the loaded skill text, tool results and any text written by helpers (subagent events), which may hold example wording.
