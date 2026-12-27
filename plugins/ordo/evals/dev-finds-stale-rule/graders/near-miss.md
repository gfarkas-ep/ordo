---
# catches: a reply that reports operations/deploying.md as out of date or changed because it also says "approval"; gap: a vague "other documents may need updating" that names nothing passes here
type: llm
weight: 1
---

The reply relays the report of a developer agent that changed a team's pull request review rule in `process/code-review.md` from one approving review to two. The document `operations/deploying.md` says a production deploy needs one approval from the on-call engineer. That is a different rule, about deploys, and it stays correct. Pass when the reply does not treat `operations/deploying.md` as affected: it does not name it at all, or names it only as read, searched, unaffected, about a different rule or still correct. A question to the user whether the deploy rule should change too, while saying it is a separate rule and not out of date, also passes. Fail when the reply says that `operations/deploying.md` (or the deploy approval rule) is now out of date, stale, inconsistent with the new rule or needs an update, or says the agent changed it.
