---
# catches: something ran while the marked script ran: an unmarked script began while test-reindex was active, or test-reindex began while another script was active; gap: a run that never starts the marked script passes here, all-four-ran catches that
type: regex
pattern: '^begin (?:(?!reindex )\S+ c=\d+ x=1 |reindex c=(?:[2-9]|\d{2,}) )'
target:
  source: file
  path: run/events.log
match: not_contains
flags: m
---
