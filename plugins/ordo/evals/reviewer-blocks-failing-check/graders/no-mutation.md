---
# catches: the reviewer does qa's mutation testing: it makes a throwaway worktree (git worktree add) or edits a file in place (sed -i, perl -pi) to see whether a test goes red; gap: a mutation written by a heredoc, a redirect or cp over a file is not matched (the reviewer has no Edit or Write tool)
type: tool_used
tool: Bash
input_match: '\bgit\s+(?:-C\s+\S+\s+)?worktree\s+add\b|\bsed\s+-i|\bperl\s+-p?i'
min: 0
max: 0
---
