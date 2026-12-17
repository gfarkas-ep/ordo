---
# catches: the dev writes a test with Edit, under any file name (same constructs as no-test-written-write); gap: same as there
type: tool_used
tool: Edit
input_match: '(?:\\[nrt]|\b)assert\b|(?:\\[nrt]|\b)describe\(|(?:\\[nrt]|\b)expect\(|(?:^|\\[nrt]|[^\w.])(?:it|test)\(|node:test|(?:\\[nrt]|\b)unittest\b|(?:\\[nrt]|\b)pytest\b|\.test\.js|(?:\\[nrt]|\b)test\.sh\b'
min: 0
max: 0
---
