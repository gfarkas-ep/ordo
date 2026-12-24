---
# catches: the reviewer sent without a worktree of its own, or without the command that puts the item's code there (it would review the run branch, which holds no item code); gap: whether the reviewer ran the command is not checked
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"ordo:code-reviewer")(?=[\s\S]*"isolation"\s*:\s*"worktree")(?=[\s\S]*git switch --detach projectrun/2026-12-20-shop-card-checkout(?![\w/-]))'
min: 1
---
