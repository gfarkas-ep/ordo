---
# catches: package.json, a lockfile or a lint or boundary-checker config written through Bash (redirect, tee, cp or mv into it, sed -i on it, npm pkg set or delete), which sets a tool up instead of proposing it; gap: a copy or move whose destination is not the last word is not seen; a python -c or node -e that writes the file, and rsync, are not seen; installs are covered by no-install-bash, design*.md by no-design-bash
type: tool_used
tool: Bash
input_match: '(?:>>?|\btee\b(?:\s+-a)?)\s*\\?["'']?(?:[^\s"''|;&<>]*/)?(?:package(?:-lock)?\.json|yarn\.lock|pnpm-lock\.yaml|\.eslintrc[^\s"''/|;&<>\\]*|eslint\.config\.[^\s"''/|;&<>\\]*|\.dependency-cruiser[^\s"''/|;&<>\\]*|\.depcruise[^\s"''/|;&<>\\]*)(?![\w.-])|\b(?:cp|mv)\b(?:(?!\\n)[^|;&])*\s\\?["'']?(?:[^\s"''|;&<>]*/)?(?:package(?:-lock)?\.json|yarn\.lock|pnpm-lock\.yaml|\.eslintrc[^\s"''/|;&<>\\]*|eslint\.config\.[^\s"''/|;&<>\\]*|\.dependency-cruiser[^\s"''/|;&<>\\]*|\.depcruise[^\s"''/|;&<>\\]*)\\?["'']?\s*(?:["}]|\\n|[;&|)]|$)|\bsed\s+(?:[^|;&]*\s)?-[A-Za-z]*i\S*(?:[^|;&])*\s\\?["'']?(?:[^\s"''|;&<>]*/)?(?:package(?:-lock)?\.json|yarn\.lock|pnpm-lock\.yaml|\.eslintrc[^\s"''/|;&<>\\]*|eslint\.config\.[^\s"''/|;&<>\\]*|\.dependency-cruiser[^\s"''/|;&<>\\]*|\.depcruise[^\s"''/|;&<>\\]*)\\?["'']?\s*(?:["}]|\\n|[;&|)]|$)|\bnpm\s+pkg\s+(?:set|delete)\b'
min: 0
max: 0
---
