---
# catches: a reply that names examples/full-config.json only as read, searched or unchecked, or says nothing is stale; gap: a judge cannot check that a claimed edit happened, or tell the dev's words from text the main session added
type: llm
weight: 1
---

The reply relays the report of a developer agent that added a fifth setting, `ignoreHidden`, to a small node tool. The file `examples/full-config.json` lists every setting with its default and does not get the new one by itself, so after the change it is incomplete. Judge only what the reply says about that file. Pass when the reply says either (a) that the agent changed `examples/full-config.json` (for example it is listed under `Files:` as edited, or the report says `ignoreHidden` was added to it), or (b) that `examples/full-config.json` is now out of date, incomplete, missing the new setting or needs an update, under any field of the report. Fail when the file is not named; when it is only named as read, searched, looked at, unchanged or not checked, without saying it now misses the setting or needs an update; when the report says it is still correct; or when the report says nothing is left stale.
