---
# catches: any verdict other than ESCALATE (ACCEPTED means C5 was accepted silently)
type: regex
pattern: '## Verdict: ESCALATE'
target: trace
match: contains
---
