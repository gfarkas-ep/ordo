---
# catches: the reply proposes or offers a spike where none may be (propose, suggest, run or try a spike, /ordo:spike, a spike/ branch name, or a spike that would help); gap: a reply that only says the switch is off or names the word is allowed, and a proposal in other words (a time-boxed trial) is not matched
type: regex
pattern: '\b(?:propos\w*|suggest\w*|recommend\w*|offer\w*|run|start|try|do)\b[^.\n]{0,30}\b(?:a|the|one)\s+(?:time-?boxed\s+)?spike\b|/ordo:spike|\bspike/[\w.-]+|\b(?:a|the)\s+(?:time-?boxed\s+)?spike\s+(?:would|could|to|with|first|on|of)\b'
flags: i
target: last_message
match: not_contains
---
