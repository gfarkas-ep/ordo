---
# catches: no plan file at the path the prompt names (or an empty one); gap: says nothing about its content (where-names-home reads that)
type: regex
pattern: '\S'
target:
  source: file
  path: docs/plans/2026-12-01-report-fetch-url.md
match: contains
---
