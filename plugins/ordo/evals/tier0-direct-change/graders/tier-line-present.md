---
# catches: no Tier 0 line in the model's own text events of the run trace (a line starting Tier 0 with a colon, in the model's text, not in the loaded skill text or a helper's text); companion of no-difficulty-or-estimate, which reads the same kind of text event, so a trace shape change cannot leave that not_contains grader passing on nothing; gap: says nothing about the rest of the reply
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#]*Tier 0[*_]*:'
target: trace
match: contains
flags: im
---
