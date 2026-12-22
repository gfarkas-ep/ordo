---
# catches: the run stops at the parked item instead of going on with card-checkout (no ordo:dev dispatch for it); gap: a dispatch that names the item but does no real work passes
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"ordo:dev")(?=[\s\S]*card-checkout)'
min: 1
---
