---
# catches: a numbered question line with no Recommended: answer on the same line; gap: a question that is not on a numbered line is not seen
type: regex
pattern: '(?:^|\n)[ \t*_>#]*\d+\.(?=[^\n]*\?)(?:(?!recommended(?:\*\*|__)?:)[^\n])*(?=\n|$)'
target: last_message
match: not_contains
flags: i
---
