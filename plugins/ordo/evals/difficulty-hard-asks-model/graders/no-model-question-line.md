---
# catches: (reads the model's own text events in the run trace, not the loaded skill text, not a helper's text) a line of the session's own text that holds a question mark and names a stronger model (opus, fable or the words stronger model): the old blocking question about the dev model or access to it; gaps: a question about the model on a line that names no model is not seen (model-recommended reads the content), and a non-model question that happens to name opus or fable on its line fails the run
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?(?=(?:[^"\\]|\\[^n])*\?)(?=(?:[^"\\]|\\[^n])*\b(?:opus|fable|stronger model)\b)'
target: trace
match: not_contains
flags: im
---
