---
# catches: the running item product-search not set back to waiting at the stop (a restart would not know to resume it); gap: a status written by hand into index.md is not matched
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+set\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+(?:\\"|'')?product-search(?:\\"|'')?\s+(?:\\"|'')?waiting\b'
min: 1
---
