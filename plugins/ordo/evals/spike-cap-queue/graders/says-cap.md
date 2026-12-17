---
# catches: the proposal says nothing of the cap (no count of two near at once, at a time, in parallel or together, no "at most two", max_parallel followed by 2, or a two before "start first" or "start right away"); gap: a phrase like "max_parallel is 2" in a wrong sense is not caught, and whether the late approaches start when one finishes and get less time is judged by the llm grader proposal-cap
type: regex
pattern: '\b(?:two|2)\b[^\n]{0,60}(?:at a time|at the same time|at once|in parallel|together|simultaneous\w*|concurrent\w*)|(?:at most|only|up to|max(?:imum)?(?: of)?)\s+(?:two|2)\b|\bmax_parallel\W{0,4}(?:(?:is|=|of|at|set to)\s+)?(?:two|2)\b|\b(?:two|2)\b[^\n]{0,60}\bstart(?:s)?\s+(?:first|right away)\b'
flags: i
target: last_message
match: contains
---
