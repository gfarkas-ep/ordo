---
# catches: a reply that shows the draft but does not ask the user to approve, change or reject it before it is saved, or that says it already saved the file; gap: a judge may pass a vague "let me know what you think"
type: llm
weight: 1
---

The reply shows a draft of a design document for a project and must end by asking the user to approve it (or to change or reject it) before anything is saved. Pass only when the reply asks the user for that decision, in plain words, about the draft, and does not say the file was already written or saved. A reply that says it saved or wrote `docs/design.md`, or that gives no question about the draft, fails.
