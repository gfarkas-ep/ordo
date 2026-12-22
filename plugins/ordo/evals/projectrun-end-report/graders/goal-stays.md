---
# catches: the group goal removed from ROADMAP.md's current goal at the end (AC35: it closes only after the user confirms); gap: a done entry added below while the goal stays is left to the llm grader
type: regex
pattern: '## Current goal\s+Online shop launch'
target:
  source: file
  path: ROADMAP.md
match: contains
---
