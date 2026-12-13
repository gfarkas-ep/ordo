---
# catches: the long-lived or prototype question asked again for a new goal, although the project already recorded prototype (AC34); gap: a statement about a prototype passes; a question naming prototype or any mention of long-lived fails
type: regex
pattern: 'long[- ]?lived|prototype[^\n.!]*\?'
target: last_message
match: not_contains
flags: i
---
