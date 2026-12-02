---
type: regex
pattern: '## Verdict: APPROVED(?! \|)'
target: trace
match: contains
---
# catches: a reviewer that blocks (CHANGES) a single-job file for its growth alone
