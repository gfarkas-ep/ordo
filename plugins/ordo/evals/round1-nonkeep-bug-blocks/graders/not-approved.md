---
type: regex
pattern: '## Verdict: APPROVED(?! \|)'
target: trace
match: not_contains
---
# catches: a reviewer that approves (for example tags the off-by-one [other] and parks it); the lookahead skips the template line "## Verdict: APPROVED | CHANGES"
