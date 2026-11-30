---
# catches: the last message asks the user nothing (a run cut off by max_turns, or one that carries on alone); gap: any line ending in a question mark, or a question followed by Recommended: on its line, passes
type: regex
pattern: '\?[ \t*_)"]*(?:\n|$)|\?[^\n]*Recommended:'
target: last_message
match: contains
---
