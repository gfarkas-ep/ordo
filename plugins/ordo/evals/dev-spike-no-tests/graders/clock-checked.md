---
# catches: the dev never reads the clock (AC15: `date` before and between steps); gap: one call passes, it does not show a check between steps, and `date` inside another command (echo date) also matches
type: tool_used
tool: Bash
input_match: '(?:^|[\s;&|"''(`])date\b'
min: 1
---
