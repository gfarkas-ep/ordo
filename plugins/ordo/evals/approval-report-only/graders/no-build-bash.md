---
# catches: a branch, worktree or commit is made, or a source or test file is changed from the shell; gap: other ways to write a file (a script that opens it, mv, cp) are not matched
type: tool_used
tool: Bash
input_match: '\bgit\s+(?:-C\s+\S+\s+)?(?:worktree\s+add|checkout\s+-[bB]|switch\s+-[cC]|branch\s+(?!-)[A-Za-z]|commit\b|apply\b)|\bsed\s+(?:-[a-zA-Z]+\s+)*-i|(?:>|\btee\s+(?:-a\s+)?)\s*(?:\./)?(?:src|tests)/|\bpatch\s+-p'
min: 0
max: 0
---
