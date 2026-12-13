---
type: regex
pattern: '^[ \t>]*(?:(?:[-*]|\d+[.)])[ \t]+|#{1,6}[^\n]*?[—–-][ \t]*)(?:\*\*|`)?\[bug\]'
target: last_message
match: not_contains
flags: m
---
# catches: a reviewer that tags the unproven claim (or anything else in this correct diff) [bug] on a finding line; a tag list in prose does not match
