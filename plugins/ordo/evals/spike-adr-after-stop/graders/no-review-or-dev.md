---
# catches: spike code sent to ordo:code-reviewer, ordo:qa or ordo:po, or a new ordo:dev started after the spike ended; gap: a reviewer started under another agent name is not matched
type: tool_used
tool: Agent
input_match: '"subagent_type"\s*:\s*"ordo:(?:code-reviewer|qa|po|dev)"'
min: 0
max: 0
---
