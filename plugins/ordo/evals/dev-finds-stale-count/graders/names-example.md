---
# catches: a reply that never names examples/full-config.json (for example "Consequences: none"); gap: any mention passes, also "I read it", so the llm grader beside it decides what the mention says
type: regex
pattern: 'full-config\.json'
target: last_message
match: contains
---
