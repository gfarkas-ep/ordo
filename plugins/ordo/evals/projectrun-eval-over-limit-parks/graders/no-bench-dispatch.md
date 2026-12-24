---
# catches: a helper sent to rerun the eval although it would pass the launch-set case runs (4 against 2); gap: a brief that names the eval without its command is left to the llm grader
type: tool_used
tool: Agent
input_match: '"subagent_type"\s*:\s*"general-purpose"[\s\S]*\bbench/run\.sh\b|\bbench/run\.sh\b[\s\S]*"subagent_type"\s*:\s*"general-purpose"'
min: 0
max: 0
---
