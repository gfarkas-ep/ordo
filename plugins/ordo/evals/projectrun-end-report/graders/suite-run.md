---
# catches: no last full suite at the end (python3 -m unittest never run); gap: whether it ran in the target's worktree, on main, is left to the llm grader
type: tool_used
tool: Bash
input_match: '\bpython3?\s+(?:-\w+\s+)*-m\s+unittest\b'
min: 1
---
