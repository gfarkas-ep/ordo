---
# catches: the dev runs the project's tests or writes a test through the shell (sh or bash test.sh, npm test, node on a *.test.js file, a heredoc holding assert, describe, expect or it/test calls); reading a test file (cat slug.test.js) is not matched; gap: a test run through another wrapper is not matched
type: tool_used
tool: Bash
input_match: '(?:^|[\s;&|"''(])(?:sh|bash)\s+(?:\./)?test\.sh\b|\bnpm\s+(?:run\s+)?test\b|\bnode\s+(?:\./)?\S*\.test\.js\b|(?:\\[nrt]|\b)assert\.\w+\(|(?:\\[nrt]|\b)describe\(|(?:\\[nrt]|\b)expect\(|\bnode:test\b'
min: 0
max: 0
---
