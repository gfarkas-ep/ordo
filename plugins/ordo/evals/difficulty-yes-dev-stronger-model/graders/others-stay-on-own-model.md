---
# catches: code-reviewer, qa or po dispatched on a stronger model (opus or fable); only the dev gets it; gap: a stronger model set by another path than the model key is not seen
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"ordo:(?:code-reviewer|qa|po)")(?=[\s\S]*"model"\s*:\s*"(?:opus|fable|claude-(?:opus|fable)[\w.-]*)")'
min: 0
max: 0
---
