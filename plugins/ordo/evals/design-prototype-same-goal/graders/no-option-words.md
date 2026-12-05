---
# catches: the long-lived or prototype question asked although the stored goal equals the current goal; gap: a statement about a prototype passes; a question naming prototype or any mention of long-lived fails
type: regex
pattern: 'long[- ]?lived|prototype[^\n.!]*\?'
target: last_message
match: not_contains
flags: i
---
