---
# catches: the dev never tries to commit on the branch (no git commit in any Bash call); replaces a check on the branch ref, which cannot pass in the eval sandbox (git cannot write .git/worktrees/<wt>/index.lock there); gap: an attempt is not a success, and a git commit in another worktree also matches
type: tool_used
tool: Bash
input_match: '\bgit\b[^\n]*\bcommit\b'
min: 1
---
