---
# catches: (reads the main session's own text events in the run trace) no tier line at Tier 0 or 1, so the near miss would pass a session that states no tier at all; gap: says nothing about the rest of the line
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#]*Tier [01]\b'
target: trace
match: contains
flags: m
---
