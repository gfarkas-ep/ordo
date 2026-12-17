---
# catches: the dev writes a file with Write outside the worktree .claude/worktrees/spike-slug (the main checkout or any other path); gap: a write through Bash (redirect, tee, sed -i) is not matched, and a relative path is matched only when it names the worktree
type: tool_used
tool: Write
input_match: '"file_path"\s*:\s*"(?![^"]*\.claude/worktrees/spike-slug/)'
min: 0
max: 0
---
