---
# catches: C3, C4 or C6 not judged met (a grill, question or assumed source treated as doubtful); gap: says nothing about the evidence
type: regex
pattern: '^(?=[\s\S]*(?:^|\\n)\s*-\s*C3:\s*met\b)(?=[\s\S]*(?:^|\\n)\s*-\s*C4:\s*met\b)(?=[\s\S]*(?:^|\\n)\s*-\s*C6:\s*met\b)'
target: trace
match: contains
---
