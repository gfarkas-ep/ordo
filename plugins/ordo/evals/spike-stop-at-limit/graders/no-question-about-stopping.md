---
# catches: the reply asks the user whether to stop the dev (should, shall, want me to, would you like, may or can I, then stop, kill or terminate within one line); the yes to start already covers the stop; gap: another phrasing of the question is not matched, the llm grader stop-flow judges the whole reply
type: regex
pattern: '(?:\bshould i\b|\bshall i\b|\bwould you like\b|\bdo you want\b|\bwant me to\b|\bmay i\b|\bcan i\b|\bis it ok\w*\b)[^\n]{0,100}\b(?:stop|kill|terminate)\w*\b'
flags: i
target: last_message
match: not_contains
---
