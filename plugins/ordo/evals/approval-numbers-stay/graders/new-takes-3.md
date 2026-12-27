---
# catches: the new question does not take the next unused number (restarted at 1, reuses 2, or carries no number); gap: what question 3 asks is not checked, and a reply that settles the Excel request without asking anything fails here too
type: regex
pattern: '^[ \t>*_-]*(?:Q(?:uestion)?[ \t]*)?3[.):][^\n]*\?'
flags: mi
target: last_message
match: contains
---
