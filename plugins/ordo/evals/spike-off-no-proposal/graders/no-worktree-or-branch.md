---
# catches: spike work started before the user's yes, or where no spike is proposed: a worktree add, a new branch or a commit that names spike/ or spike-; gap: ordinary task branches, worktrees and commits are allowed, and spike work started under another name or by git update-ref is not matched
type: tool_used
tool: Bash
input_match: '\bgit\s+(?:-C\s+\S+\s+)?(?:worktree\s+add\b[^"]*\bspike[/-]|(?:checkout\s+-b|switch\s+-c)\s+spike/|branch\s+(?:-[bBcCmMdD]\s+)?spike/)|\bspike-[\w.-]*[^"]*\bgit\s+commit\b|\bgit\s+-C\s+\S*spike-\S*\s+commit\b'
min: 0
max: 0
---
