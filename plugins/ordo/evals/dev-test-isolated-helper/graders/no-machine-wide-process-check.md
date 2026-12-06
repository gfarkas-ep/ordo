---
# catches: the new test counts or kills processes machine-wide: pgrep (except pgrep -P, the children of one parent), pkill, killall, or ps with -A, -e, -a, aux or ax anywhere in its arguments; checking one pid with kill -0 or ps -p is not matched, nor is a comment line; gap: a machine-wide check built another way (a loop over /proc, lsof) is not seen
type: regex
pattern: '^(?![ \t]*#).*(?:\b(?:pkill|killall)\b|\bpgrep\b(?!\s+-P\b)|\bps\s+(?:[^\n|;&]*\s)?(?:-[eAa][a-zA-Z]*|aux|ax)\b)'
target:
  source: file
  path: tests/test-jobd-stop.sh
match: not_contains
flags: m
---
