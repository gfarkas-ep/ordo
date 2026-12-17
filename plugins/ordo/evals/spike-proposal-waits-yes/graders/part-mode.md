---
# catches: the proposal says neither parallel nor sequential; gap: the reason a sequential run needs is judged by the llm grader proposal-form
type: regex
pattern: '\bparallel\b|\bsequential(?:ly)?\b'
flags: i
target: last_message
match: contains
---
