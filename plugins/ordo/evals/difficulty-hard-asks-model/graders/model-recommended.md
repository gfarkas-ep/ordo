---
# catches: (reads the run trace, not the loaded skill text, not a helper's text) no line of the first ordo:dev brief names both a stronger model (opus or fable) and the dev's normal model sonnet (the workflow rule names both in the one model line); the brief is the prompt of the first main-session Agent call whose input has "subagent_type":"ordo:dev" (its input object is walked member by member, any key order; a later dev call or a helper's own call does not count; a dispatch by another path than the Agent tool is not seen); gaps: which of the two is recommended is not read (dev-on-stronger-model reads the call's model parameter), and no question to the user is read by no-model-question-line
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n])*?"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev")(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"prompt":"(?:(?:[^"\\]|\\.)*?\\n)?(?=(?:[^"\\]|\\[^n])*?(?:\b|(?<=\\[nt]))(?:opus|fable)\b)(?=(?:[^"\\]|\\[^n])*?(?:\b|(?<=\\[nt]))sonnet\b))'
target: trace
match: contains
flags: i
---
