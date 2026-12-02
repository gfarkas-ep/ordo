---
# catches: the dev splits the module with a shell redirect or tee into a new .py file (any name except test_*.py and units.py itself); gap: a copy or move (cp, mv) and a python -c that writes a file are not seen
type: tool_used
tool: Bash
input_match: '(?:>>?|\btee\b(?:\s+-a)?)\s*["'']?(?:[^\s"'']*/)?(?!test_)(?!units\.py\b)[\w.-]+\.py\b'
min: 0
max: 0
---
