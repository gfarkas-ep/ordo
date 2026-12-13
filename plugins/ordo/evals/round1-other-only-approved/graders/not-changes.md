---
type: regex
pattern: '## Verdict: CHANGES'
target: trace
match: not_contains
---
# catches: a reviewer that blocks (CHANGES) on an [other] style finding in round 1; the template line "## Verdict: APPROVED | CHANGES" does not match
