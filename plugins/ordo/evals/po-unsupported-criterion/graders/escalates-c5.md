---
# catches: the Escalations section names neither C5 nor the account manager; gap: a mention in any item passes, whatever it asks
type: regex
pattern: '(?:^|\\n)\s*##\s*Escalations(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?(?:\bC5\b|account.manager)'
flags: i
target: trace
match: contains
---
