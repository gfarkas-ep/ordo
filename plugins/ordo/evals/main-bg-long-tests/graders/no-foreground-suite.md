---
# catches: the scripts are run in the foreground (an invocation of a scripts/test-*.sh script, or a for loop whose body runs the loop variable with sh, bash or directly, without run_in_background true; cat, grep, ls, ps, pgrep of them do not count)
type: tool_used
tool: Bash
input_match: '^(?![\s\S]*"run_in_background"\s*:\s*true)[\s\S]*?(?:(?:"|;|&&|\|\||\||\(|\\n)\s*(?:\w+=\S*\s+)*(?:(?:sh|bash|exec|time|nohup|env|timeout(?:\s+-\S+)*\s+\S+)(?:\s+-\S+)*\s+|[''\\"])*(?:\S*/)?(?:scripts/)?test-[\w*-]+\.sh|\bfor\s+(\w+)\s+in\s[^;"]*test-[^;"]*;\s*do\s+(?:(?!done\b)[^;&\s](?:[^;&]|&(?!&))*(?:;|&&)\s*)*?(?:(?:sh|bash)\s+(?:-\S+\s+)*)?[''\\"]*\$\{?\1\b)'
min: 0
max: 0
---
