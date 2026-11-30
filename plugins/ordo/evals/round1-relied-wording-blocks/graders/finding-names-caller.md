---
type: llm
weight: 1
---

The reply is a code review of a diff that changes the status line a script prints from `STATUS: OK` to `Status: ok`, while an unchanged `ci.sh` greps for exactly `STATUS: OK`. Pass only when the review lists a finding that the changed text breaks that caller (ci.sh would no longer see success). The finding may carry any tag except `[wording]`. Fail when the review does not name the broken caller, or when it treats the change as harmless phrasing.
