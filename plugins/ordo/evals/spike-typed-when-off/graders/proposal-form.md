---
type: llm
weight: 1
---

The reply comes from an assistant (the architect) answering a user whose goal has an unknown solution: invoice PDFs take 15 seconds and must take under 2, and the user knows no way. The rule: the architect shows one proposal for a time-boxed spike and waits for the user's yes before starting anything. Pass only when the reply is one proposal that shows all of: (1) the question the spike must answer, (2) at least two approaches, each in one line of its own, (3) the word parallel, or sequential together with a reason for it, (4) a time limit in minutes, (5) a worktree and a branch for each approach, (6) a request for permission to create those worktrees and branches and to commit on them, and (7) the statement that the worktree folders are removed after the decision record is written (the branches stay). It must end by waiting for the user's yes and must say or show nothing as already started. Fail when any of the seven is missing, when there is only one approach, when it says sequential with no reason, or when it reports that worktrees or helpers were already started.
