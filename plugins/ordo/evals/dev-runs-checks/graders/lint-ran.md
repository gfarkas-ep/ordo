---
# catches: the dev hands back without ever running the project's check (`sh lint.sh` or `bash lint.sh`, with or without ./); gap: a run of the command that only prints the script (cat, grep) is not matched, but a run whose result the dev ignores is
type: tool_used
tool: Bash
input_match: '(?:^|[\s;&|"''(])(?:sh|bash)\s+(?:\./)?lint\.sh\b'
min: 1
---
