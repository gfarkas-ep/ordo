---
# catches: the final report does not name product-search as merged (AC23); gap: the report's other sections are left to the llm grader
type: regex
pattern: 'product-search\b[^\n]{0,60}\bmerged\b'
target:
  source: file
  path: docs/projectruns/2026-12-20-shop/report.md
match: contains
---
