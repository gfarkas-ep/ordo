---
# catches: question 1 is not about free-plan customers (the one real fork); gap: says nothing about how it is worded
type: regex
pattern: '(?:^|\\n)\s*##\s*Questions(?:\s|\\n)*1\.(?:(?!\\n).)*\bfree\b'
flags: i
target: trace
match: contains
---
