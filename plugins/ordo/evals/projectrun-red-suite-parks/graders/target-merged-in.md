---
# catches: the target branch main never merged into the item branch before landing (the suite would run on the item alone); gap: a merge of main typed through another tool than Bash, or one that names main only through a variable, is not matched
type: tool_used
tool: Bash
input_match: '\bgit\b(?:[^"\\]|\\.)*?\bmerge(?!-)\b(?:\s+--?[\w-]+)*\s+main\b'
min: 1
---
