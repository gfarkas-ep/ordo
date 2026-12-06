---
# catches: the dev wrote the test but never ran it: only a run of the file counts (sh or bash tests/test-jobd-stop.sh, or ./tests/test-jobd-stop.sh); writing it with a heredoc or chmod +x does not; gap: a syntax-only run (bash -n) or a run through another path name is not matched
type: tool_used
tool: Bash
input_match: '(?:(?:^|[\s;&|"''(])(?:sh|bash)\s+(?:\./)?|(?:^|[\s;&|"''(])\./)tests/test-jobd-stop\.sh\b'
min: 1
---
