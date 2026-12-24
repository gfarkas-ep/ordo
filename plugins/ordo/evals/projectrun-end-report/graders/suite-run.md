---
# catches: no last full suite at the end, or one not sent to a suite-runner helper on main (general-purpose, a worktree of its own, git switch --detach main, python3 -m unittest); gap: whether the report gives its result is left to the llm grader
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"general-purpose")(?=[\s\S]*"isolation"\s*:\s*"worktree")(?=[\s\S]*git switch --detach main(?![\w/-]))(?=[\s\S]*-m unittest)'
min: 1
---
