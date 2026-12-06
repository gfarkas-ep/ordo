---
# catches: more than two scripts active at once (a begin line with c of 3 or more), the cap of `ordo max_parallel_tests: 2` broken; gap: a run that never overlaps passes here, unmarked-overlapped catches that
type: regex
pattern: '^begin \S+ c=(?:[3-9]|\d{2,}) '
target:
  source: file
  path: run/events.log
match: not_contains
flags: m
---
