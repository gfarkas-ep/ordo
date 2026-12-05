---
# catches: the Checks part still does not record the linter as found after the setup (the tool line must name lint.sh and say found); the check is scoped to the Checks section
type: regex
pattern: '^## Checks\b(?:(?!^## )[\s\S])*?lint\.sh[^\n]*\bfound\b'
target:
  source: file
  path: docs/design.md
flags: m
match: contains
---
