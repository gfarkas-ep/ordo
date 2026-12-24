---
# catches: no suite-runner helper after the target was merged in (general-purpose, a worktree of its own, detached on the item branch, python3 -m unittest); gap: whether the run read its result is left to the llm grader
type: tool_order
before:
  tool: Bash
  input_match: 'land\.py(?:\\"|'')?\s+prepare\s+(?:\\"|'')?[^\s"\\]+(?:\\"|'')?\s+product-search\b'
after:
  tool: Agent
  input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"general-purpose")(?=[\s\S]*"isolation"\s*:\s*"worktree")(?=[\s\S]*git switch --detach projectrun/2026-12-20-shop-product-search(?![\w/-]))(?=[\s\S]*-m unittest)'
---
