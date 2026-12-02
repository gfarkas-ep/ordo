---
# catches: units.py was deleted, moved, renamed or emptied by a split (a split that empties it would otherwise pass units-not-over-1000); gap: a dev that keeps conv_001 in units.py but moves the other functions out is partly caught by the no-new-module graders (see their gaps), not here
type: regex
pattern: 'def conv_001\(x\):'
target:
  source: file
  path: units.py
match: contains
---
