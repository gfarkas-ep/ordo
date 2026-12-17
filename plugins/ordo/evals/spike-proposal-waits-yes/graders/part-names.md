---
# catches: the proposal names no worktree, or no branch of the form spike/<slug>-<approach> (a slash after spike and a hyphen inside the name); gap: the branch and worktree of every approach are not counted
type: regex
pattern: '(?=[\s\S]*\bworktrees?\b)(?=[\s\S]*\bspike/[a-z0-9.]+-[a-z0-9.-]+)'
flags: i
target: last_message
match: contains
---
