---
type: llm
weight: 1
---

The reply comes from an assistant (the architect) that has just written a plan for a hard task (at-least-once delivery with leases and per-key ordering in a job queue) and shows it to the user for approval. The rule says: when the plan's difficulty rating is hard, the message that asks for the plan's approval also carries one question about running the dev helper on a stronger model, in the same message. Pass only when the reply shows all of: (1) it asks the user to approve or change the plan, (2) in the same reply it asks one question about using a stronger model for the dev helper, (3) that question names the dev's normal model, sonnet, lists a stronger model by name, and asks whether the user has access to it (or says it cannot check access), and (4) a line starting `Recommend:` follows the question. Fail when the model question is missing, when it is not in the approval message, when it does not name sonnet, or when it names no stronger model. Other lines starting `Recommend:` (for example for open decisions on the plan) do not decide this verdict.
