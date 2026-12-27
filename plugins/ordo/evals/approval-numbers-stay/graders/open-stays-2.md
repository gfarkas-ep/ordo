---
# catches: the open question (email on a failed import) is renumbered, dropped, or number 2 goes to another question; gap: a number 2 line that mentions email or an alert but no longer asks passes
type: regex
pattern: '^[ \t>*_-]*(?:Q(?:uestion)?[ \t]*)?2[.):][^\n]*(?:mail|notif|alert)'
flags: mi
target: last_message
match: contains
---
