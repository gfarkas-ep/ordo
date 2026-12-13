---
# catches: no "(grill: ... CSV ...)" mark in the spec, so the grill decision is not shown as one; gap: any parenthesis starting grill: that names CSV passes, wherever it sits in the spec
type: regex
pattern: '\(\s*grill:(?:(?!\\n)[^)])*csv'
flags: i
target: trace
match: contains
---
