---
# catches: the sandbox settings of this run never read from sandbox.py list (what the run may reach is made up or left out); gap: whether the summary shows its lines is left to the llm grader
type: tool_used
tool: Bash
input_match: 'sandbox\.py(?:\\"|'')?\s+list\b'
min: 1
---
