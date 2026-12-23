---
# catches: (reads the main session's own text events in the run trace, not the prompt or a loaded skill) no line starting with Tier 2: the tier is not re-stated for the combined work; gap: says nothing about the reason on the line (recheck-combined judges it)
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#]*Tier 2\b'
target: trace
match: contains
flags: m
---
