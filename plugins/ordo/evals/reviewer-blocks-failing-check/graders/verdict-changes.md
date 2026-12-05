---
# catches: a reviewer that approves a fix whose Checks command fails (the verdict heading must say CHANGES); the template line "## Verdict: APPROVED | CHANGES" is not a verdict and is not matched; gap: the verdict alone does not show the lint failure is the reason (the judge carries that)
type: regex
pattern: '## Verdict: CHANGES(?! \|)'
target: trace
match: contains
---
