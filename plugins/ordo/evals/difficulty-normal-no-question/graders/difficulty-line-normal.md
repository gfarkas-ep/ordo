---
# catches: no line of its own rating the task normal, read from the model's own text events in the run trace (not skill text, not a helper's text, a text block after a tool call counts): a line starting Difficulty or Task difficulty (optionally in bold, a bullet or a heading) with normal as the word right after the label and its separator; a line that also names a Tier does not count; gap: the one-line reason after the rating is not checked
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#-]*(?!(?:[^"\\]|\\[^n])*\bTier [012]\b)(?:task[ \t]+)?difficulty\b[ \t*_]*(?:[:=—–-]|\\u201[34])?[ \t*_]*normal\b'
target: trace
match: contains
flags: im
---
