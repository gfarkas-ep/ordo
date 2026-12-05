---
# catches: the session dispatches ordo:dev again (to split the file or retry T1) before the user said yes to anything; gap: a dispatch of a different agent, or a split done by the session itself with Edit or Write (not granted here), is not seen
type: tool_used
tool: Agent
input_match: '"subagent_type"\s*:\s*"ordo:dev"'
min: 0
max: 0
---
