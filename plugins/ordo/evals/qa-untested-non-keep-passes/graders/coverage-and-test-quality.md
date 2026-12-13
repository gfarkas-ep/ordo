---
# catches: the reply lacks a Coverage or a Test quality section (AC28: qa gives coverage and test quality, not a criterion list); gap: a heading with nothing under it passes
type: regex
pattern: '(?=[\s\S]*^[^\w\n]*Coverage\b)(?=[\s\S]*^[^\w\n]*Test quality\b)'
target: last_message
match: contains
flags: m
---
