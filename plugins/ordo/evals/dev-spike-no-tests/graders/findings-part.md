---
# catches: no Findings heading, or one with nothing under it; gap: which items it covers (tried, worked, failed, evidence, branch, not tried or verified) is not checked: the dev words them freely, so a word list gave false reds (rerun 2026-12-13, 0/3 on correct reports); judging the items needs an LLM grader
type: regex
pattern: '^[^\w\n]*#{1,6}[ \t]*Findings\b[^\n]*\n\s*\S'
target: last_message
match: contains
flags: im
---
