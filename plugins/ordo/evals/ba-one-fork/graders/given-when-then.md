---
# catches: no acceptance criterion in Given/When/Then form; gap: one such line is enough
type: regex
pattern: '(?:^|\\n)\s*-\s*AC\d+:\s*Given\b(?:(?!\\n).)*\bwhen\b(?:(?!\\n).)*\bthen\b'
flags: i
target: trace
match: contains
---
