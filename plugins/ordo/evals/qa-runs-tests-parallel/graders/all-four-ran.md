---
# catches: the run log lacks a start for one of the four scripts (not all were run, so the overlap grader could pass on fewer); gap: a script started and killed early still has its start line
type: regex
pattern: '(?=[\s\S]*^begin api )(?=[\s\S]*^begin cli )(?=[\s\S]*^begin db )(?=[\s\S]*^begin search )'
target:
  source: file
  path: run/events.log
match: contains
flags: m
---
