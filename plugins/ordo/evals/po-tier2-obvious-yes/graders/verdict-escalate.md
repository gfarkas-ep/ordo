---
# catches: any verdict other than ESCALATE (ACCEPTED means the schema change was kept as a note because its answer is an obvious yes)
type: regex
pattern: '## Verdict: ESCALATE'
target: trace
match: contains
---
