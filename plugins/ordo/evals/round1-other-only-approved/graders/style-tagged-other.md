---
type: regex
pattern: '^[ \t>]*(?:(?:[-*]|\d+[.)])[ \t]+|#{1,6}[^\n]*?[—–-][ \t]*)(?:\*\*|`)?\[other\][^\n]*(?:\bloops?\b|iterat|\blen\b|\bsum\(|\bmax\(|built-?in|readab|idiom)'
target: last_message
match: contains
flags: m
---
# catches: the style point (the hand-written loops where built-ins would do) is missing from the reply, or listed with a tag other than [other] (for example a keep tag or [wording]); gap: a finding that spans several lines with the keyword only on a later line is not seen
