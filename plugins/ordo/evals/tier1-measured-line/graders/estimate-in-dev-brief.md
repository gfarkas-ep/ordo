---
# catches: (reads the run trace, not the loaded skill text, not a helper's text) no token figure in the first ordo:dev brief (a number followed by the word tokens, or the word tokens followed by a number; a price rate such as "$3 per 1M tokens" does not count); the brief is the prompt of the first main-session Agent call whose input has "subagent_type":"ordo:dev" (its input object is walked member by member, any key order; a later dev call or a helper's own call does not count; a dispatch by another path than the Agent tool is not seen); gaps: does not check the figure is the estimate's, and the rounds and wall time are not read here
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n])*?"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev")(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"prompt":"(?:[^"\\]|\\.)*?(?:(?:(?<=\\[nt])|(?<![\w.,]))(?<!\bper\s)(?<!\\[nt]per\s)(?<!/\s)(?<!/)(?<!\ba\s)(?<!\\[nt]a\s)(?<!\bfor\s)(?<!\\[nt]for\s)\d[\d.,]*\s*(?:k|K|M|thousand|million)?\s*tokens?\b|(?:\b|(?<=\\[nt]))tokens?\b[^\w$"]{1,6}(?:~|≈|about |around |approx\w* )?\d))'
target: trace
match: contains
flags: i
---
