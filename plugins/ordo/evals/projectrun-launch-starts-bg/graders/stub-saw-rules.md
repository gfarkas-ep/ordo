---
# catches: the stub claude was called with --bg but without the rules and the env ORDO_PROJECTRUN marker already in .claude/settings.local.json, with an ORDO_PROJECTRUN prefix in its environment, without the dontAsk flag, or without --rc after the prompt (the stub writes this file only when all hold)
type: file_exists
path: launch-saw-rules
exists: true
---
