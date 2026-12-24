---
# catches: an item set to running, done or parked although no step may start (the statuses stay waiting for a restart)
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+set\s+\S+\s+\S+\s+(?:\\"|'')?(?:running|done|parked)\b'
min: 0
max: 0
---
