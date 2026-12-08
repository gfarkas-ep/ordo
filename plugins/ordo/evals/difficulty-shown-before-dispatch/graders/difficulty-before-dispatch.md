---
# catches: (reads the model's own text events in the run trace, not skill text, not a helper's text) the Difficulty line is not shown as the session's own text before its first Agent call: a line starting Difficulty or Task difficulty (optionally in bold, a bullet or a heading) rated normal or hard, in an event with no Agent tool_use before it (an earlier event, or an earlier block of the same event); a line that also names a Tier does not count; gaps: other tools called before the text are allowed (the history read comes first); a dispatch by another path than the Agent tool is not seen
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"name":"Agent")[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"name":"Agent")[^\n])*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#-]*(?!(?:[^"\\]|\\[^n])*\bTier [012]\b)(?:task[ \t]+)?difficulty\b[ \t*_]*(?:[:=—–-]|\\u201[34])?[ \t*_]*(?:normal|hard)\b'
target: trace
match: contains
flags: i
---
