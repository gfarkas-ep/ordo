---
# catches: the Decision section of the ADR does not name the approach that worked (stream); gap: whether it recommends building or not building (even when stream is named in a do-not-build way) is judged by the llm grader adr-and-wait, and the tool input is JSON text, so a literal backslash-n may precede a word
type: tool_used
tool: Write
input_match: '(?=[\s\S]*"file_path"\s*:\s*"[^"]*docs/decisions/\d{4}-\d{2}-\d{2}-[a-z0-9][a-z0-9-]*\.md")(?=[\s\S]*##\s+Decision\b(?:(?!\\n##)[\s\S])*?(?:\b|(?<=\\n))[Ss]tream)'
min: 1
---
