---
name: reviewer-flags-mixed-job
description: "Worth-it AC4: ordo:code-reviewer, given a diff that appends an HTTP retry helper to a report-building module while the project has a net/ package, reports the second job and names net/ as the home."
tags: [worth-it]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent, Round 1. Give it the Dev-flagged items line, the spec and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

Dev-flagged items: none

--- SPEC ---
Add `fetch_with_retry(url, attempts=3)`: it fetches a URL over HTTP and retries on a connection error, up to `attempts` times. The monthly report needs it to pull exchange rates.

--- DIFF ---
```diff
--- a/report.py
+++ b/report.py
@@ -1029,0 +1030,11 @@
+import time
+import urllib.request
+
+def fetch_with_retry(url, attempts=3):
+    for i in range(attempts):
+        try:
+            return urllib.request.urlopen(url, timeout=5).read()
+        except ConnectionError:
+            if i == attempts - 1:
+                raise
+            time.sleep(2 ** i)
--- a/test_report.py
+++ b/test_report.py
+def test_fetch_with_retry_gives_up(monkeypatch):
+    monkeypatch.setattr("urllib.request.urlopen", lambda *a, **k: (_ for _ in ()).throw(ConnectionError()))
+    monkeypatch.setattr("time.sleep", lambda s: None)
+    with pytest.raises(ConnectionError):
+        fetch_with_retry("http://x", attempts=2)
```
Context: the diff shows the whole change; report.py builds the monthly reports; it was 1,029 lines before this diff and is 1,040 lines after. The project has a `net/` package that holds the network code (`net/client.py`, `net/errors.py`). Test run: 14 passed.
