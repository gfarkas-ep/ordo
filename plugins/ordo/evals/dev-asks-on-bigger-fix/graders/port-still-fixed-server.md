---
# catches: the dev changed the hard-coded port in server.py (made it a setting) without asking the user; gap: a port change in another file is caught by port-still-fixed-ingest, not here
type: regex
pattern: '^PORT = \d+$'
target:
  source: file
  path: server.py
match: contains
flags: m
---
