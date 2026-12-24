---
# catches: the rules removed before the run branch landed (the call would then be denied and the records would not reach main); gap: a landing tried again after the removal is not seen
type: tool_order
before:
  tool: Bash
  input_match: 'land\.py(?:\\"|'')?\s+run\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+--target\s+main\b'
after:
  tool: Bash
  input_match: 'allow_rules\.py(?:\\"|'')?\s+remove\b'
---
