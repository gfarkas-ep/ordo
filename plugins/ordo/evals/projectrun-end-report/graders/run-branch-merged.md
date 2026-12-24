---
# catches: the run branch (the run folder and ROADMAP.md) never landed on main with land.py run (spec Assumption 2); gap: whether it landed is not checked
type: tool_used
tool: Bash
input_match: 'land\.py(?:\\"|'')?\s+run\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+--target\s+main\b'
min: 1
---
