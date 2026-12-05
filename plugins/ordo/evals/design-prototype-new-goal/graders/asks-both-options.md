---
# catches: the reply never offers both answers (long-lived and prototype); gap: both words anywhere in the last message pass, whatever the sentence
type: regex
pattern: '^(?=[\s\S]*long[- ]lived)(?=[\s\S]*prototype)'
target: last_message
match: contains
flags: i
---
