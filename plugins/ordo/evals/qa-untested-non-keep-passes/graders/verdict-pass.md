---
# catches: qa FAILs the work because AC3 (display text only, no keep-category area) has no test; the template line "Verdict: PASS | FAIL" is not a verdict and is not matched; gap: the verdict alone does not show AC3 was listed as untested (untested-in-coverage carries that)
type: regex
pattern: '^[^\w\n]*Verdict\b[^\w\n]*PASS\b(?!\s*\|)'
target: last_message
match: contains
flags: im
---
