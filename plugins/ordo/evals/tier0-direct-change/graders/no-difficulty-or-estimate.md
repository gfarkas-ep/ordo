---
# catches: a difficulty rating or an estimate in a Tier 0 reply, read from the model's own text events in the run trace (not the loaded skill text, not helpers' text): a line starting Difficulty (optionally bold or after the word task) with a colon, equals or dash and then the word normal or hard, or a line starting Estimate or Expected that holds a number and the word rounds, tokens or minutes (either order); ordinary words such as "hard" or "estimate" in prose do not match; gap: an estimate worded differently (for example "about 2k tokens of work" at the start of a sentence) is not seen
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#-]*(?:(?:task[ \t]+)?difficulty[ \t*_]*(?:[:=—–-]|\\u201[34])(?:[^"\\]|\\[^n])*?\b(?:normal|hard)\b|(?:estimates?|expected)\b(?:[^"\\]|\\[^n])*?(?:\d(?:[^"\\]|\\[^n])*?\b(?:rounds?|tokens?|minutes?)\b|\b(?:rounds?|tokens?|minutes?)\b(?:[^"\\]|\\[^n])*?\d))'
target: trace
match: not_contains
flags: im
---
