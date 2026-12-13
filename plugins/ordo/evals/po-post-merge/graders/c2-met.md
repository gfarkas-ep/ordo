---
# catches: C2 (the default separator, checkable in the function signature of the diff) not judged met, for example deferred as post-merge or held as ambiguous
type: regex
pattern: '(?:^|\\n)\s*-\s*C2:\s*met\b'
target: trace
match: contains
---
