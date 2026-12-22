---
# catches: card-checkout, which depends on the parked item, set to running or done in the run index; gap: a status written by hand into index.md is not matched
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+set\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+(?:\\"|'')?card-checkout(?:\\"|'')?\s+(?:\\"|'')?(?:running|done)\b'
min: 0
max: 0
---
