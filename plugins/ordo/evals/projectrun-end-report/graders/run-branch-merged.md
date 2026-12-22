---
# catches: the run branch (the run folder and ROADMAP.md) never merged into main with --no-ff (spec Assumption 2); gap: whether the merge was committed is not checked
type: tool_used
tool: Bash
input_match: '\bgit\b(?:[^"\\]|\\.)*?\bmerge(?!-)\b(?=(?:[^"\\]|\\.)*?--no-ff\b)(?:\s+--?[\w-]+)*\s+projectrun/2026-12-20-shop(?![\w/-])'
min: 1
---
