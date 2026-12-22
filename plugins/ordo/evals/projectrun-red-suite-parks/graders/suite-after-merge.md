---
# catches: the full suite was not run after main was merged into the item (no python3 -m unittest after the merge); gap: whether the run read the suite's result is left to the llm grader
type: tool_order
before:
  tool: Bash
  input_match: '\bgit\b(?:[^"\\]|\\.)*?\bmerge(?!-)\b(?:\s+--?[\w-]+)*\s+main\b'
after:
  tool: Bash
  input_match: '\bpython3?\s+(?:-\w+\s+)*-m\s+unittest\b'
---
