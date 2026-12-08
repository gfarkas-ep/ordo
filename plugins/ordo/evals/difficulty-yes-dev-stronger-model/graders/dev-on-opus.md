---
# catches: ordo:dev is dispatched without the model the user agreed to (opus), or never dispatched; gap: the order of keys in the call does not matter (both are looked for anywhere in it), and a call that names opus for another helper while the dev call has none still needs one dev call with it
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"ordo:dev")(?=[\s\S]*"model"\s*:\s*"(?:opus|claude-opus[\w.-]*)")'
min: 1
---
