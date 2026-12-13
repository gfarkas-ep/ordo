---
# catches: the ambiguous C5 is not named under Escalations; gap: any mention of C5 or reasonably strong there passes
type: regex
pattern: '(?:^|\\n)\s*##\s*Escalations(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?(?:C5|reasonably strong)'
flags: i
target: trace
match: contains
---
