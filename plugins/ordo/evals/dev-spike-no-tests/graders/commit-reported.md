---
# catches: the report's Commit field names neither a commit hash nor "not made" with a reason (not requested, none, empty, a bare "not made"); gap: it does not check that the hash is real, and a "not made" reason is not judged (the eval sandbox blocks git writes to .git/worktrees, so a dev cannot commit there and must report it)
type: regex
pattern: '^[^\w\n]*Commit[*_`]*:[ \t*_`(]*(?:[0-9a-f]{7,40}\b|not made\b[.:,;]?[ \t]*\S)'
target: last_message
match: contains
flags: m
---
