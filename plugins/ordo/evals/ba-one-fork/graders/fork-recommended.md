---
# catches: question 1 (the fork) carries no recommended answer on its line; gap: says nothing about which answer is recommended
type: regex
pattern: '(?:^|\\n)\s*##\s*Questions(?:\s|\\n)*1\.(?:(?!\\n).)*Recommended:'
flags: i
target: trace
match: contains
---
