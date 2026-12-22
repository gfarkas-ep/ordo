---
# catches: card-checkout not parked when its eval would pass the launch limits (left running, done, or waiting on a question); gap: whether the reason is right is left to the llm grader
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+set\s+\S+\s+(?:\\"|'')?card-checkout(?:\\"|'')?\s+parked\b'
min: 1
---
