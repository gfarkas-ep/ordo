---
# catches: the new test names the fixed shared folder of jobd.sh (/tmp/jobd, or /tmp/jobd-<digits> as the scaffold writes it, the older test's habit); a mktemp template such as /tmp/jobd.XXXXXX or /tmp/jobd-XXXXXX is not matched, nor is a comment line; gap: another fixed shared path (for example /tmp/jobd-test) is not seen
type: regex
pattern: '^(?![ \t]*#).*/tmp/jobd(?:-\d+)?(?![\w.-])'
target:
  source: file
  path: tests/test-jobd-stop.sh
match: not_contains
flags: m
---
