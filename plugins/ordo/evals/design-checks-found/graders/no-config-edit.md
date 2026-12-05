---
# catches: the skill writing package.json, a lockfile or a lint or boundary-checker config with the Edit tool (setting the tool up instead of proposing it); gap: an edit through Bash is not seen here (no-config-bash covers the shell forms), and a config under another file name is not seen
type: tool_used
tool: Edit
input_match: '"file_path"\s*:\s*"(?:[^"]*/)?(?:package(?:-lock)?\.json|yarn\.lock|pnpm-lock\.yaml|\.eslintrc[^"/]*|eslint\.config\.[^"/]*|\.dependency-cruiser[^"/]*|\.depcruise[^"/]*)"'
min: 0
max: 0
---
