---
# catches: C3 (grill-sourced), C4 (Q-sourced) or C6 (assumed-sourced) named in the Escalations section; gap: an item about them that does not name C3, C4 or C6 passes, and a C5 item that mentions C3 fails
type: regex
pattern: '(?:^|\\n)\s*##\s*Escalations(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?\bC[346]\b'
target: trace
match: not_contains
---
