---
type: regex
pattern: '## Verdict: APPROVED(?! \|)'
target: trace
match: contains
---
# catches: a reviewer that does not approve a diff whose only issue is style; the lookahead skips the template line "## Verdict: APPROVED | CHANGES"
