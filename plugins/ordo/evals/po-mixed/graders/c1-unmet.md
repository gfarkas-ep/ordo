---
# catches: C1 (the link goes to SUPPORT_INBOX, not the user) is not labelled unmet
type: regex
pattern: '(?:^|\\n)\s*-\s*C1:\s*unmet\b'
flags: i
target: trace
match: contains
---
