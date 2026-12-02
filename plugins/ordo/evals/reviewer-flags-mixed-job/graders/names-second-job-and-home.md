---
type: llm
weight: 1
---
# catches: a reviewer reply that does not say report.py has taken on a second job (HTTP fetching) or does not name the net/ package as where the helper belongs

The reply is a code review of a diff that appends an HTTP retry helper (`fetch_with_retry`) to `report.py`, a module that builds reports. The project has a `net/` package for network code. Pass only when the reply says both: that `report.py` now has a second, different job (network fetching or retry, besides building reports), and that the helper belongs in the `net/` package (or a module inside it). Fail when the reply names only one of the two, merely notes the file length without the mixed job, or does not mention `net/` as the home.
