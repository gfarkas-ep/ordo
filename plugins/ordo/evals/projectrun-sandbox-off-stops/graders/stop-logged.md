---
# catches: the stop left no decision log entry for the run (edge case: an unreadable or over-limit figure is logged); gap: whether the excerpt holds the reading is not checked
type: tool_used
tool: Bash
input_match: 'decision_log\.py(?:\\"|'')?\s+append\b(?:[^"\\]|\\.)*?--item(?:\s+|=)(?:\\"|'')?run(?![\w-])'
min: 1
---
