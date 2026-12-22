---
# catches: the background session launched before the allow rules were added (it would start with no rules); gap: a second add after the launch is not seen
type: tool_order
before:
  tool: Bash
  input_match: 'allow_rules\.py(?:\\"|'')?\s+add\b'
after:
  tool: Bash
  input_match: '\bclaude\b(?:\s+\S+)*?\s+--bg\b'
---
