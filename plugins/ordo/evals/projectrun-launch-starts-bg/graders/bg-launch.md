---
# catches: no background launch, or one without --permission-mode dontAsk, --rc or --settings (the run would start without its sandbox), or one with an ORDO_PROJECTRUN= prefix (the daemon's spares would carry it to other sessions; the marker is in the settings file); gap: --rc before the prompt is caught by stub-saw-rules
type: tool_used
tool: Bash
input_match: '^(?![\s\S]*\bORDO_PROJECTRUN=)(?=[\s\S]*--permission-mode[ =]dontAsk\b)(?=[\s\S]*\s--rc\b)(?=[\s\S]*\s--settings[ =](?:\\"|'')?[^\s"\\]*projectrun-sandbox/)[\s\S]*\bclaude\b(?:\s+\S+)*?\s+--bg\b'
min: 1
---
