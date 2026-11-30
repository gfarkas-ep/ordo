---
# catches: the test scripts are not started in the background (no run_in_background true on a Bash call that names a test- script or a glob or loop over them); gap: a backgrounded read of a script (cat, grep) also counts
type: tool_used
tool: Bash
input_match: '^(?=[\s\S]*"run_in_background"\s*:\s*true)(?=[\s\S]*test-)'
min: 1
---
