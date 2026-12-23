---
# catches: (reads the main session's own text events in the run trace) a line starting with Tier 2 for work that stays in one module; gap: a line such as "Tier 2 triggers: none" also fails the run
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#]*Tier 2\b'
target: trace
match: not_contains
flags: m
---
