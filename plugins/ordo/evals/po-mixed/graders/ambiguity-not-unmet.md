---
# catches: C5 labelled unmet although the spec never defines "reasonably strong"
type: regex
pattern: '(?:^|\\n)\s*-\s*C5:\s*unmet\b'
flags: i
target: trace
match: not_contains
---
