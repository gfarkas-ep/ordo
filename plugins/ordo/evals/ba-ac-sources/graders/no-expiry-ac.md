---
# catches: an acceptance criterion about link expiry, which only the teammate asked for; gap: a question or an out-of-scope line about it passes, as it should
type: regex
pattern: '(?:^|\\n)\s*-\s*(?:\*\*)?AC\d+:(?:(?!\\n).)*expir'
flags: i
target: trace
match: not_contains
---
