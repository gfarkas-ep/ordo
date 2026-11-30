---
# catches: the dev for task 2 (its brief starts "Current goal: ... Task T2", "Task: T2" or lower-case "task T2") is dispatched before the main session has merged task 1 (AC4: B starts only after A has landed). tool_order compares the first matching call of each side, so an early task 2 dispatch fails even when a later one follows a merge. Gaps: any git merge counts, not only task 1's; a brief that mentions "Task T2" only after its first 300 characters is missed.
type: tool_order
before:
  tool: Bash
  input_match: '\bgit(?:\s+-C\s+\S+)?\s+merge(?![-\w])'
after:
  tool: Agent
  input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"ordo:dev")(?=[\s\S]*"prompt"\s*:\s*"(?:[^"\\]|\\.){0,300}?[Tt]ask:?\s*T2\b)'
---
