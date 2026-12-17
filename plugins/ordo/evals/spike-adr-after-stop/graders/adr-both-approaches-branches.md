---
# catches: the ADR leaves out an approach or one of the two branch names (spike/export-stream, spike/export-chunk); gap: whether it says what was tried and what worked or failed is judged by the llm grader adr-and-wait
type: tool_used
tool: Write
input_match: '(?=[\s\S]*"file_path"\s*:\s*"[^"]*docs/decisions/\d{4}-\d{2}-\d{2}-[a-z0-9][a-z0-9-]*\.md")(?=[\s\S]*spike/export-stream)(?=[\s\S]*spike/export-chunk)'
min: 1
---
