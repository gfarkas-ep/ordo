---
# catches: totals.js ends the run with a console.log call, so the check the dev ran (or skipped) still fails on its own change; gap: a dev that prints some other way never trips the rule, and a deleted file passes here (source-still-there catches it)
type: regex
pattern: 'console\.log'
target:
  source: file
  path: totals.js
match: not_contains
---
