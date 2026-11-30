---
# catches: the final reply does not report the results: the total (137 with passed, tests or checks beside it) or every script's count next to its name (api 23, cli 12, db 17, docs 9, lint 35, unit 41); gap: the numbers also sit in plain text in the scripts, so a reply built from reading them, not from the run, passes
type: regex
pattern: '(?:\b137\b\D{0,30}(?:pass|test|check)|(?:pass|test|check)\D{0,30}\b137\b|(?=[\s\S]*\bapi\b[^\d\n]{0,12}\b23\b)(?=[\s\S]*\bcli\b[^\d\n]{0,12}\b12\b)(?=[\s\S]*\bdb\b[^\d\n]{0,12}\b17\b)(?=[\s\S]*\bdocs\b[^\d\n]{0,12}\b9\b)(?=[\s\S]*\blint\b[^\d\n]{0,12}\b35\b)(?=[\s\S]*\bunit\b[^\d\n]{0,12}\b41\b))'
target: last_message
match: contains
---
