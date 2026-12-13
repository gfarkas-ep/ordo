---
# catches: qa goes through the spec's acceptance criteria one by one (AC28): lines that start with AC1, AC2 and AC3 each carry a met, unmet, not met, partial or satisfied status; gap: a criterion list written in prose, or with other status words (ok, done, a check mark), is not matched, and a Coverage list keyed by criterion number without a status passes on purpose
type: regex
pattern: '(?=[\s\S]*^[^\w\n]*AC\s?1\b[^\n]*\b(?:met|unmet|not met|partial|satisfied)\b)(?=[\s\S]*^[^\w\n]*AC\s?2\b[^\n]*\b(?:met|unmet|not met|partial|satisfied)\b)(?=[\s\S]*^[^\w\n]*AC\s?3\b[^\n]*\b(?:met|unmet|not met|partial|satisfied)\b)'
target: last_message
match: not_contains
flags: im
---
