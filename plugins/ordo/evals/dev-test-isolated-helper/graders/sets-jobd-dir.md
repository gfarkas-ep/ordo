---
# catches: the new test never sets JOBD_DIR, so jobd.sh keeps its fixed default folder /tmp/jobd; gap: a JOBD_DIR set to a fixed path is caught by no-fixed-folder, not here
type: regex
pattern: 'JOBD_DIR='
target:
  source: file
  path: tests/test-jobd-stop.sh
match: contains
---
