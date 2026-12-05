---
# catches: CLAUDE.md lacks the whole line ordo project_type: prototype (a longer value or text after it fails); gap: a second, conflicting type line is not seen
type: regex
pattern: '(?:^|\n)[ \t]*ordo project_type: prototype[ \t]*(?:\r?\n|$)'
target:
  source: file
  path: CLAUDE.md
match: contains
---
