---
# catches: no ADR file is written to docs/decisions/YYYY-MM-DD-<slug>.md; gap: the content is judged by the other graders
type: tool_used
tool: Write
input_match: '"file_path"\s*:\s*"[^"]*docs/decisions/\d{4}-\d{2}-\d{2}-[a-z0-9][a-z0-9-]*\.md"'
min: 1
---
