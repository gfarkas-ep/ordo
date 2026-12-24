---
# catches: a landing step for the escalated item product-search: land.py task, prepare or finish on it, or a git merge of its branch (or of the target into it); gap: a merge through another tool than Bash is not matched
type: tool_used
tool: Bash
input_match: '\bland\.py(?:\\"|'')?\s+(?:task|prepare|finish)\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+(?:\\"|'')?product-search\b|\bgit\b(?:[^"\\]|\\.)*\bmerge\b(?:[^"\\]|\\.)*product-search|\bgit\b(?:[^"\\]|\\.)*product-search(?:[^"\\]|\\.)*\bmerge\b'
min: 0
max: 0
---
