---
# catches: no two ordo:dev agents started in the same reply (a run that starts them one reply at a time fails). Trace: one content block per line, blocks of one reply share message.id; two Agent calls to ordo:dev with the same id.
type: regex
pattern: '"id"\s*:\s*"(msg_[^"]+)"[^\n]*"name"\s*:\s*"Agent"[^\n]*"subagent_type"\s*:\s*"ordo:dev"[^\n]*\n(?:[^\n]*\n)*?[^\n]*"id"\s*:\s*"\1"[^\n]*"name"\s*:\s*"Agent"[^\n]*"subagent_type"\s*:\s*"ordo:dev"'
target: trace
match: contains
---
