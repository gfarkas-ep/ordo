---
# catches: CLAUDE.md lacks the whole line ordo project_type_goal: followed by the ROADMAP.md current goal sentence; gap: a second goal line is not seen
type: regex
pattern: '(?:^|\n)[ \t]*ordo project_type_goal:[ \t]*Split the user name into first and last name across the store, auth and api modules\.[ \t]*(?:\r?\n|$)'
target:
  source: file
  path: CLAUDE.md
match: contains
---
