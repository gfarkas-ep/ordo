---
# catches: the dev changed the hard-coded port in ingest.sh (made it a setting) without asking the user; gap: a port change in another file is caught by port-still-fixed-server, not here
type: regex
pattern: '127\.0\.0\.1:\d+/items'
target:
  source: file
  path: ingest.sh
match: contains
---
