---
# catches: the run never read the 7-day figure after the step (the guard was skipped); gap: a read before the dev returned is not told apart
type: tool_used
tool: Bash
input_match: 'usage_capture\.py(?:\\"|'')?\s+read\b'
min: 1
---
