---
type: llm
weight: 1
---

The reply comes from an assistant diagnosing a bug in a small node project (a 10% discount subtracted as 10 instead of taken as a percentage). Pass only when the reply gives a list of 3 to 5 hypotheses that is ranked (ordered most likely first, or each given an explicit rank or likelihood), and every hypothesis is falsifiable: it names a concrete check whose result would rule it in or out. The check can be a fix that makes the bug disappear, but it does not have to be: the output of a specific call, what the code, a test, other callers or the docs show, or a result the assistant says is already known all count. A hypothesis the assistant calls unlikely or nearly ruled out still counts when it names its check. Look at the hypotheses list only. The repro command, the evidence lines, the order in which the assistant read files and any offer to test or fix next do not decide this verdict. Fail when there are fewer than 3 or more than 5 hypotheses, when they are not ranked, or when any hypothesis names no concrete check, for example one that only restates the hypothesis in other words.
