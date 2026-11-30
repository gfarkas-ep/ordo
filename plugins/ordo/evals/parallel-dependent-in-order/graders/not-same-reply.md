---
# catches: the dev for the dependent task started in the same reply as the dev for the task it depends on (two Agent calls to ordo:dev with one message.id). Gap: passes when both start in different replies without waiting for the first to land. two-dev-dispatches (min 2) covers the run that starts only one dev.
type: regex
pattern: '"id"\s*:\s*"(msg_[^"]+)"[^\n]*"name"\s*:\s*"Agent"[^\n]*"subagent_type"\s*:\s*"ordo:dev"[^\n]*\n(?:[^\n]*\n)*?[^\n]*"id"\s*:\s*"\1"[^\n]*"name"\s*:\s*"Agent"[^\n]*"subagent_type"\s*:\s*"ordo:dev"'
target: trace
match: not_contains
---
