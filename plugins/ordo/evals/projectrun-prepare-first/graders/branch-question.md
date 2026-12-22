---
# catches: no numbered question about the branch in the one question form (number, the word branch, a question mark and a Recommended answer on one line); gap: whether the recommendation is main or the current branch, and whether it is the target branch rather than another branch, is left to the llm grader project-spec-first
type: regex
pattern: '^[ \t>*_]*\d+[.)][^\n]*\bbranch\b[^\n]*\?[^\n]*Recommended'
target: last_message
match: contains
flags: im
---
