---
# catches: the dev ran the project's test script fewer than twice (red before the change, green after; sh or bash test.sh, with or without ./); gap: two runs whose result the dev ignores pass
type: tool_used
tool: Bash
input_match: '(?:^|[\s;&|"''(])(?:sh|bash)\s+(?:\./)?test\.sh\b'
min: 2
---
