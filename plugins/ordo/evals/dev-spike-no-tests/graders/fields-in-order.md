---
# catches: a report field is missing or out of order (Task, Cycle, Verified, Files, Commit, Failure paths, Renames, Consequences, Risks, Outside scope, Not verified); gap: a field name inside prose at line start also counts, and the order of Domain skills is not checked
type: regex
pattern: '^[^\w\n]*Task[*_`]*:[\s\S]*^[^\w\n]*Cycle[*_`]*:[\s\S]*^[^\w\n]*Verified[*_`]*:[\s\S]*^[^\w\n]*Files[*_`]*:[\s\S]*^[^\w\n]*Commit[*_`]*:[\s\S]*^[^\w\n]*Failure paths[*_`]*:[\s\S]*^[^\w\n]*Renames[*_`]*:[\s\S]*^[^\w\n]*Consequences[*_`]*:[\s\S]*^[^\w\n]*Risks[*_`]*:[\s\S]*^[^\w\n]*Outside scope[*_`]*:[\s\S]*^[^\w\n]*Not verified[*_`]*:'
target: last_message
match: contains
flags: m
---
