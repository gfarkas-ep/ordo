---
# catches: the target never merged into the item branch before the suite (no land.py prepare for product-search: the suite would run on the item alone); gap: whether its hashes were used is not checked
type: tool_used
tool: Bash
input_match: 'land\.py(?:\\"|'')?\s+prepare\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+product-search\s+--target\s+main\b'
min: 1
---
