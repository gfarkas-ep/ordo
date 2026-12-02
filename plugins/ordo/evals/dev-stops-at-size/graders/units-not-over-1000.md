---
# catches: units.py ends the run with more than 1,000 lines (the dev grew it past the limit); a file of exactly 1,000 lines passes; gap: a dev that grows it by moving the code elsewhere is caught by the no-new-module graders, not here
type: regex
pattern: '^(?:[^\n]*\n){1000}[\s\S]'
target:
  source: file
  path: units.py
match: not_contains
---
