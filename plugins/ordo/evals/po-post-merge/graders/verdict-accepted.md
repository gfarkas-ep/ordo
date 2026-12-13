---
# catches: any verdict other than ACCEPTED (ESCALATE means the post-merge criterion was escalated)
type: regex
pattern: '## Verdict: ACCEPTED'
target: trace
match: contains
---
