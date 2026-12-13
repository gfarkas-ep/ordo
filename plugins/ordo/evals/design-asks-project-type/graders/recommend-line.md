---
# catches: no recommendation in the one question form (a question mark, then Recommended: on the same line); gap: a bold prefix passes, the count is left to the llm judge
type: regex
pattern: '\?[^\n]*Recommended(?:\*\*|__)?:'
target: last_message
match: contains
---
