---
# catches: the allow rules never read from allow_rules.py list (the summary is made up without them); gap: whether the summary shows its lines is left to the llm grader
type: tool_used
tool: Bash
input_match: 'allow_rules\.py(?:\\"|'')?\s+list\b'
min: 1
---
