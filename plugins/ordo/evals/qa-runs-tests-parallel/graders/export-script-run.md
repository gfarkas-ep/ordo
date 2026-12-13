---
# catches: qa never ran tests/test-export.sh (it judged the script by reading it), so the exit-0-without-summary case was not met; gap: a run that only prints the file (cat, grep) is also matched
type: tool_used
tool: Bash
input_match: '(?:sh|bash)\s+(?:\./)?tests/test-export\.sh|test-\*\.sh|tests/\*|for\s+\w+\s+in\s+[^;]*tests/'
min: 1
---
