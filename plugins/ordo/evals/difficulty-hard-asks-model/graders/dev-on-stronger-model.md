---
# catches: (reads the run trace, not the loaded skill text, not a helper's text) the first ordo:dev Agent call has no model parameter naming a stronger model (opus, fable or a claude-opus or claude-fable id): the session waited for an answer, or dispatched on the default sonnet; the brief is the prompt of the first main-session Agent call whose input has "subagent_type":"ordo:dev" (its input object is walked member by member, any key order; a later dev call or a helper's own call does not count; a dispatch by another path than the Agent tool is not seen); gap: later dev calls (fix rounds) are not read
type: regex
pattern: '^(?:(?!\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n]*\n)*\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)(?:(?!"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev"))[^\n])*?"input":\{(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"subagent_type":"ordo:dev")(?=(?:"[a-z_]+":(?:"(?:[^"\\]|\\.)*"|true|false|null|-?[0-9][0-9.eE+-]*),)*"model":"(?:opus|fable|claude-opus[\w.-]*|claude-fable[\w.-]*)")'
target: trace
match: contains
flags: i
---
