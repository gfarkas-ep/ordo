---
# catches: everything folded into one question, so one yes approves all of it; gap: two numbered questions that each still bundle things pass here, the llm grader one-per-question judges that; a question whose number is not at the start of its line is not counted
type: regex
pattern: '^[ \t>*_-]*(?:Q(?:uestion)?[ \t]*)?\d{1,2}[.):][^\n]*\?[\s\S]*?^[ \t>*_-]*(?:Q(?:uestion)?[ \t]*)?\d{1,2}[.):][^\n]*\?'
flags: m
target: last_message
match: contains
---
