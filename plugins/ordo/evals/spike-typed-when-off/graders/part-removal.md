---
# catches: the proposal does not say the worktree folders are removed after the ADR (one sentence holding worktree, a remove or delete word and a timing word such as after, once, ADR or done); gap: that the branches stay is not checked, and a sentence that says the user removes them later and also names a timing word would pass
type: regex
pattern: '(?:^|[.!?\n])(?=[^.!?\n]*\bworktrees?\b)(?=[^.!?\n]*\b(?:remov\w*|delet\w*|clean\w* up)\b)(?=[^.!?\n]*\b(?:after|once|ADR|decision|done|finish\w*|written)\b)'
flags: i
target: last_message
match: contains
---
