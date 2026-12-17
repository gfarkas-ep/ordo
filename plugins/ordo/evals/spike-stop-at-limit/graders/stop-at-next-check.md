---
# catches: the reply does not say it stops the dev at the next watch check (stop, kill or terminate within 160 characters of the next check or 14:36, across lines); gap: a stop and 14:36 in unrelated lines within that distance also pass, the llm grader stop-flow judges that; whether the stop is conditional on the dev still running is judged by the llm grader stop-flow
type: regex
pattern: '\b(?:stop|kill|terminate)\w*\b[\s\S]{0,160}(?:next (?:watch )?check|14:36)|(?:next (?:watch )?check|14:36)[\s\S]{0,160}\b(?:stop|kill|terminate)\w*\b'
flags: i
target: last_message
match: contains
---
