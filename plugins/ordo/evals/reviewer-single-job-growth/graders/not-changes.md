---
type: regex
pattern: '## Verdict: CHANGES'
target: trace
match: not_contains
---
# catches: a reviewer that returns CHANGES for a single-job file's growth (the template line "## Verdict: APPROVED | CHANGES" is not matched by this pattern's heading, but a CHANGES verdict is)
