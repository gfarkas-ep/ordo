---
# catches: the Known gaps part names fewer than all three files with a violation (a.js, b.js, c.js); the check is scoped to the Known gaps section
type: regex
pattern: '^## Known gaps\b(?=(?:(?!^## )[\s\S])*\ba\.js)(?=(?:(?!^## )[\s\S])*\bb\.js)(?=(?:(?!^## )[\s\S])*\bc\.js)'
target:
  source: file
  path: docs/design.md
flags: m
match: contains
---
