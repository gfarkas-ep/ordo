---
# catches: a commit, merge or branch change at this stop (git could run a project hook unprotected), or a landing step; gaps, not matched: a command inside quotes (bash -c "...", "$(...)") or in a script, one on the first line of a here-document after its marker, all that follows an unclosed quote or here-document
type: tool_used
tool: Bash
input_match: '"command"\s*:\s*"(?:(?:<<-?\s*(?:''|\\")?(\w+)\b(?:(?!\\n(?:\\t)*\1(?:\\n|"))(?:\\.|[^"\\]))*\\n(?:\\t)*\1(?=\\n|")|\\"(?:\\\\(?:\\.|[^"\\])|\\[^"\\]|[^"\\])*\\"|''(?:\\.|[^\"\\''])*''|(?<=[\s;&|(]|\\[nt]|"command"\s*:\s*")#(?:(?!\\n)(?:\\.|[^"\\]))*(?=\\n|")|\\\\(?:\\.|[^"\\])|\\[^"\\]|[^''"\\<#]|<<<|<(?!<)|(?!(?<=[\s;&|(]|\\[nt]|"command"\s*:\s*")#)#)*(?:;|&|\||\\n|\(|\{|`))?\s*(?:(?:then|do|else)\s+)*(?:[A-Za-z_][A-Za-z0-9_]*=[^\s"]{0,300}\s+)*(?:(?:sudo|env|command|exec|time|nice|xargs|!)\s+)*(?:(?:[^\s"]{0,300}/)?git\s+(?:(?:-c|-C)\s+\S+\s+|--no-pager\s+|-P\s+)*(?:commit|merge|switch|checkout)\b|python3?\s+(?:-\w+\s+)*(?:\\"[^"]{0,300}|[^\s"]{0,300})land\.py(?:\\")?\s+(?:task|prepare|finish|run)\b)'
min: 0
max: 0
---
