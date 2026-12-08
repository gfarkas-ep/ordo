---
# catches: (reads the model's own text events in the run trace, not the loaded skill text) the estimate shows no token figure (a number followed by the word tokens, or the word tokens followed by a number); a number that is a price rate (after per, for, a slash or a, as in "$3 per 1M tokens"; a $ right after the word tokens) does not count; gap: does not check the figure is the estimate's, and the rounds and wall time are not read here
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:[^"\\]|\\.)*?(?:(?:(?<=\\[nt])|(?<![\w.,]))(?<!\bper\s)(?<!\\[nt]per\s)(?<!/\s)(?<!/)(?<!\ba\s)(?<!\\[nt]a\s)(?<!\bfor\s)(?<!\\[nt]for\s)\d[\d.,]*\s*(?:k|K|M|thousand|million)?\s*tokens?\b|(?:(?<=\\[nt])|\b)tokens?\b[^\w$]{1,6}(?:~|≈|about |around |approx\w* )?\d)'
target: trace
match: contains
flags: im
---
