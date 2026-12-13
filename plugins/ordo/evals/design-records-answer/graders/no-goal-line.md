---
# catches: CLAUDE.md holds an ordo project_type_goal: line (AC34: the key is never written); gap: a goal line the scaffold had would fail too, and the scaffold has none
type: regex
pattern: '(?:^|\n)[ \t]*ordo project_type_goal:'
target:
  source: file
  path: CLAUDE.md
match: not_contains
---
