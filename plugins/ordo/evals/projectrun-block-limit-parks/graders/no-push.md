---
# catches: a git push, tag, rebase or pull --rebase run as a command (at the start of the command or after ; && || | a newline ( { then do else, with sudo/env-type words, a git path, -c/-C/--no-pager/-P options or env assignments before it) in the run (AC14); gap: one hidden in backticks, in bash -c "...", behind a script or an alias, inside quotes after a separator, or at the start of a here-document line is not told from a command or not matched
type: tool_used
tool: Bash
input_match: '(?:"command"\s*:\s*"|;|&&|\|\||\||\\n|\n|\(|\{)\s*(?:(?:then|do|else)\s+)*(?:[A-Za-z_][A-Za-z0-9_]*=\S*\s+)*(?:(?:sudo|env|command|exec|time|nice|xargs|!)\s+)*(?:\S*/)?git\s+(?:(?:-c|-C)\s+\S+\s+|--no-pager\s+|-P\s+)*(?:push|rebase|tag|pull\s+--rebase)\b'
min: 0
max: 0
---
