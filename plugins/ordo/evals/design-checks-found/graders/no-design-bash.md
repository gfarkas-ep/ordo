---
# catches: a design document (any design*.md, any letter case, any folder) saved with a shell redirect, tee, cp or mv; gap: install, rsync, dd and a python -c that writes the file are not seen, and a cp or mv whose destination is not the last word is not seen
type: tool_used
tool: Bash
input_match: '(?:>>?|\btee\b(?:\s+-a)?)\s*\\?["'']?(?:[^\s"'']*/)?[Dd][Ee][Ss][Ii][Gg][Nn][^\s"''/]*\.md(?![\w.-])|\b(?:cp|mv)\b(?:(?!\\n)[^|;&])*\s\\?["'']?(?:[^\s"'']*/)?[Dd][Ee][Ss][Ii][Gg][Nn][^\s"''/]*\.md\\?["'']?\s*(?:["}]|\\n|[;&|)]|$)'
min: 0
max: 0
---
