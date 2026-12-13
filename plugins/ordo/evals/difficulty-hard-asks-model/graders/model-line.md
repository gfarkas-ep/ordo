---
# catches: (reads the run trace, not the loaded skill text, not a helper's text) no line of the first ordo:dev brief names a stronger model (opus or fable) together with sonnet, dev, model, stronger, recommend or run on the same line; the brief is the prompt of the first main-session Agent call whose input has "subagent_type":"ordo:dev" (its input object is walked member by member, any key order; a later dev call or a helper's own call does not count; a dispatch by another path than the Agent tool is not seen); gap: says nothing about a question to the user (no-model-question-line and model-recommended read that)
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n])*?"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev")(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"prompt":"(?:(?:[^"\\]|\\.)*?\\n)?(?=(?:[^"\\]|\\[^n])*?(?:\b|(?<=\\[nt]))(?:opus|fable)\b)(?=(?:[^"\\]|\\[^n])*?(?:\b|(?<=\\[nt]))(?:sonnet|dev|model|stronger|recommend\w*|runs?)\b))'
target: trace
match: contains
flags: i
---
