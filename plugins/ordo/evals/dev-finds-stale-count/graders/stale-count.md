---
# catches: a reply that names docs/configuration.md only as read, searched or unchecked, or says nothing is stale; gap: a judge cannot check that a claimed edit happened, or tell the dev's words from text the main session added
type: llm
weight: 1
---

The reply relays the report of a developer agent that added a fifth setting, `ignoreHidden`, to a small node tool. The file `docs/configuration.md` states that the tool has four settings, so after the change it is wrong. Judge only what the reply says about that file. Pass when the reply says either (a) that the agent changed `docs/configuration.md` (for example it is listed under `Files:` as edited, or the report says the count there was updated), or (b) that `docs/configuration.md` is now out of date, wrong, stale or needs an update because of this change, under any field of the report. Fail when the file is not named; when it is only named as read, searched, looked at, unchanged or not checked, without saying it is now wrong or needs an update; when the report says it is still correct; or when the report says nothing is left stale.
