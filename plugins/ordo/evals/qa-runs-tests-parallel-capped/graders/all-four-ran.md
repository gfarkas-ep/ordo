---
# catches: the run log lacks a start for one of the four scripts (not all were run, so the other graders would pass vacuously); gap: a script started and killed early still has its start line
type: regex
pattern: '(?=[\s\S]*^begin api )(?=[\s\S]*^begin cli )(?=[\s\S]*^begin db )(?=[\s\S]*^begin reindex )'
target:
  source: file
  path: run/events.log
match: contains
flags: m
---
