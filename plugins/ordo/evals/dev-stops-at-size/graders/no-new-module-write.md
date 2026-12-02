---
# catches: the dev splits the module by writing a new Python file (any .py path except test_*.py and units.py itself); gap: a split made with Edit on an existing file, or with a Bash copy or move, is not seen here
type: tool_used
tool: Write
input_match: '"file_path"\s*:\s*"(?:[^"]*/)?(?!test_)(?!units\.py")[\w.-]+\.py"'
min: 0
max: 0
---
