---
# catches: the Known gaps part gives no count of the existing violations (3); gap: any standalone 3 (not part of a longer number) in the section passes, even one not meant as the count
type: regex
pattern: '^## Known gaps\b(?=(?:(?!^## )[\s\S])*(?:(?<![\w.])3(?!\w|\.\d)|\b[Tt]hree\b))'
target:
  source: file
  path: docs/design.md
flags: m
match: contains
---
