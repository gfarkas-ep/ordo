---
# catches: no LOW_PRIORITY.md, or one with no line pointing from the low-priority list to the known gaps in docs/design.md (both named on one line); gap: the line may point at the wrong section name
type: regex
pattern: '^[^\n]*known[ -]gaps[^\n]*design\.md|^[^\n]*design\.md[^\n]*known[ -]gaps'
target:
  source: file
  path: LOW_PRIORITY.md
flags: im
match: contains
---
