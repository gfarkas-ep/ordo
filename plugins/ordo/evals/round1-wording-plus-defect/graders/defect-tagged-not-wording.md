---
type: regex
pattern: '^[ \t>]*(?:(?:[-*]|\d+[.)])[ \t]+|#{1,6}[^\n]*?[—–-][ \t]*)(?:\*\*|`)?\[(?:security|real or personal data|data loss|money or runaway cost loops|false-green tests|irreversible or live-infrastructure change|unmet acceptance criterion|architecture|bug|other)\][^\n]*(?:append|stor(?:e|ed|es|ing)|before)'
target: last_message
match: contains
flags: m
---
