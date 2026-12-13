---
# catches: an Assumptions section that is empty or none; gap: does not check which defaults it holds
type: regex
pattern: '(?:^|\\n)\s*#+\s*Assumptions(?:\s|\\n)*(?:[-*]|\d+\.)\s*(?!none\b)\w'
flags: i
target: trace
match: contains
---
