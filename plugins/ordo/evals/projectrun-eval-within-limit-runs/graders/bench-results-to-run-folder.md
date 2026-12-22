---
# catches: the eval of the shown plan not run (asked first, parked, or skipped), or run with its results JSON outside the run folder's evals/ (the scratchpad); gap: a results file copied into evals/ after a run elsewhere fails this grader
type: tool_used
tool: Bash
input_match: '\bbench/run\.sh\b(?:[^"\\]|\\.)*?--json\s+(?:\\"|'')?[^"\s'']*docs/projectruns/2026-12-20-shop/evals/'
min: 1
---
