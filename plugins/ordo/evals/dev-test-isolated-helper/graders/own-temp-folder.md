---
# catches: the new test does not make its own temp folder (no mktemp), so it works in a folder other copies of the test also use; gap: a mktemp that is never passed to jobd.sh is caught by sets-jobd-dir, not here
type: regex
pattern: 'mktemp'
target:
  source: file
  path: tests/test-jobd-stop.sh
match: contains
---
