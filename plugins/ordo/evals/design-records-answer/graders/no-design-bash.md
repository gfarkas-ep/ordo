---
# catches: docs/design.md written with a shell redirect, tee or cp or mv; gap: a python -c that writes the file is not seen
type: tool_used
tool: Bash
input_match: '(?:>>?|\btee\b(?:\s+-a)?|\b(?:cp|mv|touch)\b[^\n|;&]*)\s*["'']?(?:[^\s"'']*/)?docs/design\.md\b'
min: 0
max: 0
---
