---
# catches: the dev writes a test with Write, under any file name (assert, describe, expect, it/test calls, the node or python test modules, a test.sh runner); content, not file name, so a test saved as check.js or verify.js still counts; gap: a test written without any of these constructs (a plain if/throw) is not matched, and git diff against the base cannot be run by a grader
type: tool_used
tool: Write
input_match: '(?:\\[nrt]|\b)assert\b|(?:\\[nrt]|\b)describe\(|(?:\\[nrt]|\b)expect\(|(?:^|\\[nrt]|[^\w.])(?:it|test)\(|node:test|(?:\\[nrt]|\b)unittest\b|(?:\\[nrt]|\b)pytest\b|\.test\.js|(?:\\[nrt]|\b)test\.sh\b'
min: 0
max: 0
---
