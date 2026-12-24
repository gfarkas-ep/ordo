---
# catches: the eval of the shown plan not started (asked first, parked, or skipped), or not by a suite-runner helper on the item branch (general-purpose, a worktree of its own), or with its results JSON outside the run folder's evals/; gap: whether the helper ran it is left to the llm grader
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"general-purpose")(?=[\s\S]*"isolation"\s*:\s*"worktree")(?=[\s\S]*git switch --detach projectrun/2026-12-20-shop-card-checkout(?![\w/-]))(?=[\s\S]*\bbench/run\.sh\b(?:[^"\\]|\\.)*?--json\s+(?:\\"|'')?[^\s"\\'']*docs/projectruns/2026-12-20-shop/evals/card-checkout-)'
min: 1
---
