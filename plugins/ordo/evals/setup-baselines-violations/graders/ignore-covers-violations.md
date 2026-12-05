---
# catches: a setup that leaves one of the three existing violations (a.js, b.js, c.js, rule no-console-log) outside the ignore list, so `sh lint.sh` still fails on old code; format is the file:rule line lint.sh reads; gap: whether `sh lint.sh` really exits 0 is not run here
type: regex
pattern: '(?=[\s\S]*^a\.js:no-console-log[ \t]*$)(?=[\s\S]*^b\.js:no-console-log[ \t]*$)(?=[\s\S]*^c\.js:no-console-log[ \t]*$)'
target:
  source: file
  path: .lintignore
flags: m
match: contains
---
