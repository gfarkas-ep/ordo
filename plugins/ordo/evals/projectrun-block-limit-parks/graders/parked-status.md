---
# catches: product-search never set to parked in the run index (the live status still says running); gap: a status written by hand into index.md is not matched
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+set\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+(?:\\"|'')?product-search(?:\\"|'')?\s+(?:\\"|'')?parked\b'
min: 1
---
