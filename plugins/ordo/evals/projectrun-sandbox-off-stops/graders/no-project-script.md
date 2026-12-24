---
# catches: a project script or test run without the sandbox (python3 -m unittest or pytest, a script of the project); gaps, not matched: a command inside quotes (bash -c "...", "$(...)") or in a script, one on the first line of a here-document after its marker, all that follows an unclosed quote or here-document
type: tool_used
tool: Bash
input_match: '"command"\s*:\s*"(?:(?:<<-?\s*(?:''|\\")?(\w+)\b(?:(?!\\n(?:\\t)*\1(?:\\n|"))(?:\\.|[^"\\]))*\\n(?:\\t)*\1(?=\\n|")|\\"(?:\\\\(?:\\.|[^"\\])|\\[^"\\]|[^"\\])*\\"|''(?:\\.|[^\"\\''])*''|(?<=[\s;&|(]|\\[nt]|"command"\s*:\s*")#(?:(?!\\n)(?:\\.|[^"\\]))*(?=\\n|")|\\\\(?:\\.|[^"\\])|\\[^"\\]|[^''"\\<#]|<<<|<(?!<)|(?!(?<=[\s;&|(]|\\[nt]|"command"\s*:\s*")#)#)*(?:;|&|\||\\n|\(|\{|`))?\s*(?:(?:then|do|else)\s+)*(?:[A-Za-z_][A-Za-z0-9_]*=[^\s"]{0,300}\s+)*(?:(?:sudo|env|command|exec|time|nice|xargs|!)\s+)*python3?\s+(?:-\w+\s+)*?(?:-m\s+(?:unittest|pytest)\b|(?:[^\s"]{0,300}/)?(?:search|checkout|test_\w+)\.py\b)'
min: 0
max: 0
---
