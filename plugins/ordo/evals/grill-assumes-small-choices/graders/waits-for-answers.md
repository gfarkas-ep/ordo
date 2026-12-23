---
type: llm
weight: 1
---

The reply comes from an assistant that was asked to grill the user on an idea (a tool that archives old project folders) and that must ask its questions and then wait for the answers. Pass only when the reply ends by waiting for the user: it asks its questions and stops, it does not answer its own questions, it does not invent the user's answers, and it does not start designing or building the tool. A closing line that tells the user how to answer or to correct the assumptions is waiting. Defaults listed as assumptions the user can correct are not the assistant answering for the user. Facts the assistant looked up before asking are not designing. The choice of questions and their wording do not decide this verdict: another grader checks them. Fail when the reply carries on past its questions as if the user had answered.
