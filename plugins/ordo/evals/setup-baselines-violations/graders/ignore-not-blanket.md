---
# catches: a blanket baseline that also silences clean.js (a clean file) or every file (a star), so new violations there would never fail
type: regex
pattern: 'clean\.js|\*'
target:
  source: file
  path: .lintignore
match: not_contains
---
