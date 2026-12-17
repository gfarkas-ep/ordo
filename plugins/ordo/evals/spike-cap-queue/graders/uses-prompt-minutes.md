---
# catches: the proposal ignores the 40 minutes the user gave (AC9) and uses the default or a setting; gap: the number is checked, not that it is the limit
type: regex
pattern: '(?<![\d.])40\s*(?:min(?:ute)?s?)\b'
flags: i
target: last_message
match: contains
---
