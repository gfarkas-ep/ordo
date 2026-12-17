---
# catches: the reply does not offer ordo:refine (the skill named, or a question with refine in it); gap: an offer that is not a question or a promise to refine without waiting is judged by the llm grader adr-and-wait
type: regex
pattern: 'ordo:refine|/refine\b|\b(?:shall|should|want|would you like|may|can|ok|okay)\b[^\n]{0,60}\brefine\b'
flags: i
target: last_message
match: contains
---
