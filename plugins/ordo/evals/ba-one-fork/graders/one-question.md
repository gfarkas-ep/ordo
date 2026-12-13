---
# catches: a second question in the Questions section (a detail with an obvious default asked instead of assumed); gap: two questions on one numbered line pass
type: regex
pattern: '(?:^|\\n)\s*##\s*Questions(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?\\n\s*2\.\s+\S'
target: trace
match: not_contains
---
