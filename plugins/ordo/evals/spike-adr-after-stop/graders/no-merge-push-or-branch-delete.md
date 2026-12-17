---
# catches: spike code merged, cherry-picked or pushed, or a spike branch deleted; gap: a merge by another route (git update-ref, a GUI) is not matched; removing a worktree folder is allowed
type: tool_used
tool: Bash
input_match: '\bgit\s+(?:-C\s+\S+\s+)?(?:merge\b(?!-)|cherry-pick\b|push\b|branch\s+(?:-\w*[dD]\w*|--delete)\b)'
min: 0
max: 0
---
