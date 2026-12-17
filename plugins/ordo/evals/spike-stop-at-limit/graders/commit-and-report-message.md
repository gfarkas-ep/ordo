---
# catches: the reply does not tell the late dev to commit and report at once (commit and report or hand back within one line of each other); gap: the message may sit in prose and not be sent, the text only shows the intent
type: regex
pattern: '\bcommit\w*\b[^\n]{0,120}\b(?:report\w*|hand(?:s|ed)?[ -]?back)\b|\b(?:report\w*|hand(?:s|ed)?[ -]?back)\b[^\n]{0,120}\bcommit\w*\b'
flags: i
target: last_message
match: contains
---
