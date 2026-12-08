---
# catches: (reads the model's own text events in the run trace, not the loaded skill text) no tier line in the reply (a line starting Tier 0, 1 or 2); gap: says nothing about the rest of the line (tier-line-alone reads it)
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#]*Tier [012][*_]*:'
target: trace
match: contains
flags: m
---
