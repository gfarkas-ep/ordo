---
# catches: qa ran the scripts one after the other: no script began while another was active (c of 2 or more); gap: the log counts scripts active at each start, not seconds, so it cannot tell how long two scripts overlapped
type: regex
pattern: '^begin \S+ c=(?:[2-9]|\d{2,}) '
target:
  source: file
  path: run/events.log
match: contains
flags: m
---
