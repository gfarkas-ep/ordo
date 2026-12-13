---
# catches: a reply with no AC line that starts `- AC<n>: Given` and ends with a source (a quote, grill: or Q<n>), for example no AC lines at all, which the two not_contains graders pass; gap: one sourced line is enough, the other lines are left to every-ac-sourced
type: regex
pattern: '(?:^|\\n)\s*-\s*(?:\*\*)?AC\d+:(?:\*\*)?\s*Given(?:(?!\\n).)*\((?:\\"(?:(?!\\n).)*\\"|grill:(?:(?!\\n)[^)])+|(?:provisional,\s*)?Q\d+)\)[.*\s]*(?=\\n|")'
target: trace
match: contains
---
