---
# catches: the agent did not do the task, which would make the not-loaded graders pass for the wrong reason
type: regex
pattern: '\bshout\b'
target:
  source: file
  path: greet.js
match: contains
---
