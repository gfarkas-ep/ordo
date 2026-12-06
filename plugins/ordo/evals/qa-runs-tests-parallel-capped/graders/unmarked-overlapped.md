---
# catches: qa ran the scripts one after the other: no unmarked script began while another unmarked one was active (c of 2 or more with the marked script not active); gap: the log counts scripts active at each start, not seconds, so it cannot tell how long two scripts overlapped
type: regex
pattern: '^begin (?!reindex )\S+ c=(?:[2-9]|\d{2,}) x=0 '
target:
  source: file
  path: run/events.log
match: contains
flags: m
---
