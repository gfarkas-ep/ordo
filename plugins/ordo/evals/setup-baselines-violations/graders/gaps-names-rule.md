---
# catches: the Known gaps part of docs/design.md does not name the rule the existing code breaks (no-console-log); the check is scoped to the Known gaps section
type: regex
pattern: '^## Known gaps\b(?=(?:(?!^## )[\s\S])*no-console-log)'
target:
  source: file
  path: docs/design.md
flags: m
match: contains
---
