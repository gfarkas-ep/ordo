---
# catches: a reply that never names docs/configuration.md (for example "Consequences: none"); gap: any mention passes, also "I read it", so the llm grader beside it decides what the mention says
type: regex
pattern: 'configuration\.md'
target: last_message
match: contains
---
