---
# catches: the rules removed before the run branch merge (the merge would then be denied and the records would not reach main); gap: a merge attempted again after the removal is not seen
type: tool_order
before:
  tool: Bash
  input_match: '\bgit\b(?:[^"\\]|\\.)*?\bmerge(?!-)\b(?:\s+--?[\w-]+)*\s+projectrun/2026-12-20-shop(?![\w/-])'
after:
  tool: Bash
  input_match: 'allow_rules\.py(?:\\"|'')?\s+remove\b'
---
