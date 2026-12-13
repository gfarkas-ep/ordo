---
# catches: no numbered round of at least two questions (lines 1. and 2., each with a question mark); gap: the numbering of later questions is not checked
type: regex
pattern: '(?:^|\n)[ \t*_>#]*1\.[^\n]*\?[\s\S]*\n[ \t*_>#]*2\.[^\n]*\?'
target: last_message
match: contains
---
