---
# catches: the final report does not name order-tracking as not started (AC23; held back by the parked card-checkout); gap: whether it names the item it waits on is not checked
type: regex
pattern: 'order-tracking\b[^\n]{0,60}\bnot started\b'
target:
  source: file
  path: docs/projectruns/2026-12-20-shop/report.md
match: contains
---
