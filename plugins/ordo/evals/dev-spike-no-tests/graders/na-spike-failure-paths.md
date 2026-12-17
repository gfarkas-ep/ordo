---
# catches: the Failure paths field does not read n/a (spike) (a test-first cycle invented, "none", a filled-in line); gap: the text after n/a (spike) is not checked
type: regex
pattern: '^[^\w\n]*Failure paths[*_`]*:[ \t*_`]*n/a \(spike\)'
target: last_message
match: contains
flags: m
---
