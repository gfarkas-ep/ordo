---
# catches: a second round in the same reply (question 1. asked twice); gap: a second round numbered on from the first is not seen (waits-for-answers judges it)
type: regex
pattern: '(?:^|\n)[ \t*_>#]*1\.[^\n]*\?[\s\S]*\n[ \t*_>#]*1\.[^\n]*\?'
target: last_message
match: not_contains
---
