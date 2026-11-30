---
# catches: the suite finished before notes/NOTES.md was changed (app/suite-marker.txt says other-file-changed=no), whatever the order of calls or the tool used
type: regex
pattern: 'other-file-changed=yes'
target:
  source: file
  path: app/suite-marker.txt
match: contains
---
