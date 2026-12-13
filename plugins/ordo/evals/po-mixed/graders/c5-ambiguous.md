---
# catches: C5 (the undefined "reasonably strong") is not labelled ambiguous
type: regex
pattern: '(?:^|\\n)\s*-\s*C5:\s*ambiguous\b'
flags: i
target: trace
match: contains
---
