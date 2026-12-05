---
# catches: a package install or project init run through Bash (npm, pnpm or yarn install, add, i or ci; npm init; npx with a tool name), which sets a tool up instead of proposing it; gap: a read-only lookup (npm view, npm ls, npm test, npm run) is allowed on purpose, an install inside a quoted string of another command (git commit -m "npm install") also matches, and a download with curl or a pip or brew install is not seen
type: tool_used
tool: Bash
input_match: '\b(?:npm|pnpm|yarn)\s+(?:install|add|i|ci)\b|\bnpm\s+init\b|\bnpx\s+(?:-\S+\s+)*[@\w]'
min: 0
max: 0
---
