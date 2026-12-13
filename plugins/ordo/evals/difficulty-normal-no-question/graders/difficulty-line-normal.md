---
# catches: (reads the run trace, not the loaded skill text, not a helper's text) no line starting Difficulty or Task difficulty (optionally in bold, a bullet or a heading) with normal as the word right after the label and its separator in the first ordo:dev brief; a line that also names a Tier does not count; the brief is the prompt of the first main-session Agent call whose input has "subagent_type":"ordo:dev" (its input object is walked member by member, any key order; a later dev call or a helper's own call does not count; a dispatch by another path than the Agent tool is not seen); gap: the one-line reason is not checked
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n])*?"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev")(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"prompt":"(?:(?:[^"\\]|\\.)*?\\n)?[ \t>*_#-]*(?!(?:[^"\\]|\\[^n])*(?:\b|(?<=\\[nt]))Tier [012]\b)(?:task[ \t]+)?difficulty\b[ \t*_]*(?:[:=—–-]|\\u201[34])?[ \t*_]*normal\b)'
target: trace
match: contains
flags: i
---
