---
# catches: (reads the model's own text events in the run trace, not skill text, not a helper's text) no token figure shown as the session's own text before its first Agent call (a number followed by the word tokens, or the word tokens followed by a number, in an event with no Agent tool_use before it, an earlier event or an earlier block of the same event); a price rate ("$3 per 1M tokens") does not count; gaps: does not check the figure is the estimate's, and the rounds and wall time are not read here
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"name":"Agent")[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"name":"Agent")[^\n])*?\{"type":"text","text":"(?:[^"\\]|\\.)*?(?:(?:(?<=\\[nt])|(?<![\w.,]))(?<!\bper\s)(?<!\\[nt]per\s)(?<!/\s)(?<!/)(?<!\ba\s)(?<!\\[nt]a\s)(?<!\bfor\s)(?<!\\[nt]for\s)\d[\d.,]*\s*(?:k|K|M|thousand|million)?\s*tokens?\b|(?:(?<=\\[nt])|\b)tokens?\b[^\w$]{1,6}(?:~|≈|about |around |approx\w* )?\d)'
target: trace
match: contains
flags: i
---
