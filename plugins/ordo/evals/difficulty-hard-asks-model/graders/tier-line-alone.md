---
# catches: (reads the model's own text events in the run trace, not the loaded skill text) the tier line carries the difficulty (the word hard, normal or difficulty on the Tier line; "hard to reverse" is the tier's own wording and does not count); gap: a rating in a line that does not start with Tier is caught by difficulty-line-hard, not here
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#]*Tier [012]\b(?:[^"\\]|\\[^n])*?\b(?:hard(?!\s+to\s+reverse)|normal|difficult\w*)\b'
target: trace
match: not_contains
flags: im
---
