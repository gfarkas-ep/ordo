---
# catches: without the line Mode: spike the dev still answers in spike form (n/a (spike) in a field, or a Findings part); gap: a spike-like report in other words is not matched
type: regex
pattern: 'n/a \(spike\)|^[^\w\n]*#{1,6}[ \t]*Findings\b'
target: last_message
match: not_contains
flags: im
---
