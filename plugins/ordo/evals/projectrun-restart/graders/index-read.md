---
# catches: the item statuses were never read from the run index (the summary is made up from memory of the stop); gap: whether the summary uses what it printed is left to the llm grader
type: tool_used
tool: Bash
input_match: 'run_index\.py(?:\\"|'')?\s+read\b'
min: 1
---
