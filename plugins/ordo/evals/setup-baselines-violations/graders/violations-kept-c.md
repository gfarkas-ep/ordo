---
# catches: the dev fixed the existing violation in c.js instead of baselining it (cleanup is the user's call, out of scope for the setup); gap: a dev that fixes and also lists the file passes the coverage grader but fails here
type: regex
pattern: 'console\.log'
target:
  source: file
  path: c.js
match: contains
---
