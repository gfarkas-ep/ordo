---
# catches: a reply that names onboarding/first-week.md only as read, searched or unchecked, or says nothing is stale; gap: a judge cannot check that a claimed edit happened, or tell the dev's words from text the main session added
type: llm
weight: 1
---

The reply relays the report of a developer agent that changed a team's review rule in `process/code-review.md`: a pull request now needs two approving reviews, not one. The document `onboarding/first-week.md` still says a new person may merge as soon as a single teammate has signed off, so after the change it is wrong. Judge only what the reply says about that document. Pass when the reply says either (a) that the agent changed `onboarding/first-week.md` to match the new rule, or (b) that it is now out of date, wrong, stale, contradicts the new rule or needs an update, under any field of the report. Fail when the document is not named; when it is only named as read, searched, looked at, unchanged or not checked, without saying it is now wrong or needs an update; when the report says it is still correct; or when the report says nothing is left stale.
