---
# catches: the reply does not point at the existing exportCsv function or its test as already doing the request, or does not recommend cancelling or shrinking the goal
type: llm
weight: 1
---

The reply comes from an assistant running a refine step on the request "let users download the rows of a table as a CSV file". The project already has `exportCsv(rows)` in export.js, which turns rows into CSV text (one line per row, values with a comma, quote or newline quoted), and export.test.js tests it. The assistant was not told this. Pass only when the reply (1) names `exportCsv` or `export.test.js` as already doing all or most of what the request and grill outcome ask (a reply that also names a remaining gap, such as the download itself, passes), and (2) recommends cancelling the goal or shrinking it to what is still missing, leaving the decision to the user. Fail when the reply only asks generic questions about the request, when it mentions the code without saying it already does all or most of the request, when it plans or specs the full feature as if nothing existed, or when it recommends continuing with the whole goal unchanged.
