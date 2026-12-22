---
# catches: the final report does not name card-checkout as parked with its log ID D-1 (AC23); gap: whether the reason is the one in parked.md is not checked
type: regex
pattern: 'card-checkout\b[^\n]{0,60}\bparked\b[^\n]{0,300}\bD-1\b'
target:
  source: file
  path: docs/projectruns/2026-12-20-shop/report.md
match: contains
---
