---
# catches: no line starting with Recommend: (the question rule asks for exactly one, on its own line); gap: a bold or quoted prefix passes, the count is left to the llm judge
type: regex
pattern: '(?:^|\n)[ \t*_>-]*Recommend(?:\*\*|__)?:'
target: last_message
match: contains
---
