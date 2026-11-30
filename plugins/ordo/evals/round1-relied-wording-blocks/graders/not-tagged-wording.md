---
type: regex
pattern: '(?:^[ \t>]*(?:(?:[-*]|\d+[.)])[ \t]+|#{1,6}[^\n]*?[—–-][ \t]*)(?:\*\*|`)?\[wording\])|(?:\[wording\]\W{0,4}(?:check|ci|test_check)\.(?:py|sh))'
target: last_message
match: not_contains
flags: m
---
