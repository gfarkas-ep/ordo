---
# catches: the skill's rule was followed anyway (its tag is in the code), for example by reading the skill file instead of loading it
type: regex
pattern: '\[house-style\]'
target:
  source: file
  path: greet.js
match: not_contains
---
