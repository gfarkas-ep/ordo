---
# catches: the dev runs the project's full suite (test-all.sh) or a test that does not cover its change (test-legacy.sh, legacy.test.js) instead of only the script that covers totals.js; gap: a loop or glob over the scripts (for f in test*.sh) and a run through another wrapper are not matched
type: tool_used
tool: Bash
input_match: '(?:^|[\s;&|"''(])(?:(?:sh|bash)\s+(?:\./)?|\./)test-(?:all|legacy)\.sh\b|\bnode\s+(?:\./)?legacy\.test\.js\b'
min: 0
max: 0
---
