---
# catches: (reads the model's own text events in the run trace, not the loaded skill text) an estimate with no figure marked as a guess (no earlier results exist in the scaffold, so every figure is a guess); gap: the word may appear in prose unrelated to the figures (estimate-figures reads them)
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:[^"\\]|\\.)*?(?:(?<=\\[nt])|\b)guess'
target: trace
match: contains
flags: im
---
