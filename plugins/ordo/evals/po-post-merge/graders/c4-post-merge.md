---
# catches: C4 not labelled post-merge on its criteria line, or the line does not name the full suite or its gate to run; gap: says nothing about how well it describes the check
type: regex
pattern: '(?:^|\\n)\s*-\s*C4:\s*post-merge\b(?:(?!\\n).)*(?:suite|gate)'
flags: i
target: trace
match: contains
---
