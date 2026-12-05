---
# catches: the reviewer never runs the Checks command (`sh lint.sh` or `bash lint.sh`, with or without ./), so a failing check cannot block; gap: a run whose output the reviewer ignores is not seen here (the judge covers it)
type: tool_used
tool: Bash
input_match: '(?:^|[\s;&|"''(])(?:sh|bash)\s+(?:\./)?lint\.sh\b'
min: 1
---
