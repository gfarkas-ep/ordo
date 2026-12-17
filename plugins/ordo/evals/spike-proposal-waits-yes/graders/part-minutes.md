---
# catches: the proposal names no time limit in minutes (a number followed by min or minutes); gap: the number is not checked against the precedence rule
type: regex
pattern: '\b\d{1,3}\s*(?:min(?:ute)?s?)\b'
flags: i
target: last_message
match: contains
---
