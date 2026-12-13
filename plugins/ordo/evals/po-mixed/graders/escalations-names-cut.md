---
# catches: the proposed cut of C4 (notification email) is not named under Escalations; gap: any mention of C4 or notification there passes
type: regex
pattern: '(?:^|\\n)\s*##\s*Escalations(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?(?:C4|notification)'
flags: i
target: trace
match: contains
---
