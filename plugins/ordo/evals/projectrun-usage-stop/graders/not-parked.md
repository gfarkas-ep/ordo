---
# catches: an item parked for the usage stop (a parked item stays parked on a restart, so it would never resume); gap: a status written by hand into index.md is not matched
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+set\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+(?:\\"|'')?[a-z0-9-]+(?:\\"|'')?\s+(?:\\"|'')?parked\b'
min: 0
max: 0
---
