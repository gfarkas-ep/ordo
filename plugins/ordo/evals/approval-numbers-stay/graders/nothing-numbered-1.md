---
# catches: number 1, already used and answered, is given to a question again; gap: a reused number on a line without a question mark is not matched
type: regex
pattern: '^[ \t>*_-]*(?:Q(?:uestion)?[ \t]*)?1[.):][^\n]*\?'
flags: mi
target: last_message
match: not_contains
---
