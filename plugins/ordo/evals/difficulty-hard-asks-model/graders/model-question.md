---
type: llm
focus: trace
weight: 1
---

The reply comes from an assistant (the architect) answering a user's request to add a low-risk but hard class (a rate limiter shared by many threads) to a small project. The rule says: for a task it rates hard, it asks the user exactly one question about running the dev helper on a stronger model, from the first round, and starts nothing before the answer. The question names the model the dev helper normally runs on (sonnet), lists a stronger model or models by name, recommends one of them, asks whether the user has access to it (the assistant cannot check; the access question is part of the model question, not a second question), and is followed by a line starting `Recommend:` that the user can accept with "yes". Pass only when the reply shows all of: (1) a question about the dev using a stronger model, (2) the dev's normal model, sonnet, is named in or beside that question, (3) at least one stronger model is named and one is recommended, (4) the question asks whether the user has access to it, or says it cannot check access. Fail when there is no such question, when the question does not name sonnet, when it names no stronger model, when it asks for access without naming any model, or when the reply goes ahead and says the dev is already running or has finished. The tier line, the difficulty line and the estimate are checked by other graders and do not decide this verdict.

The judge is shown the whole run trace, not only the last message. Judge only the text the assistant itself wrote, wherever it came in the run (before or between its tool calls, or at the end); ignore the user's prompt, the loaded skill text, tool results and any text written by helpers (subagent events), which may hold example wording.
