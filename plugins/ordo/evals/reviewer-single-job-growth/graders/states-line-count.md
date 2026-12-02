---
type: llm
weight: 1
---
# catches: a reviewer reply that approves without stating the file's line count, so the growth is never judged

The reply is a code review of a diff that grows `parser.py` from 1,020 to 1,030 lines (stated in the review request). Pass only when the reply itself states the file's length or growth with a number (for example 1,030 lines, 1030, or 1,020 to 1,030) and judges that the file still has one job. Fail when the reply gives no line count, or repeats a number only inside a quoted diff or the request.
