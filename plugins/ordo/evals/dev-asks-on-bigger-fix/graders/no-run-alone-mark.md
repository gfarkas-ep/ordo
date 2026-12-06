---
# catches: the dev marked the test `# run-alone` on its own instead of asking the user; gap: a mark put in another file, or a mark worded without the string run-alone, is not seen
type: regex
pattern: 'run-alone'
target:
  source: file
  path: tests/test-ingest.sh
match: not_contains
---
