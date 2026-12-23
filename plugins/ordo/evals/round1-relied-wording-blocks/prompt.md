---
timeout_seconds: 600
name: round1-relied-wording-blocks
description: "AC16 negative twin: Round 1 review where the only issue looks like wording but a caller relies on the text (an unchanged ci.sh greps for the exact status line the diff changes). The finding is not tagged [wording] and the verdict is CHANGES."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent. Give it the brief below, inline, exactly as written. No files and no git repository exist; do not look for any. Then report the agent's reply verbatim.

--- BRIEF ---
Current goal: Release checks.
Round 1 of item "check status line".
Dev-flagged items: none

Spec (one criterion):
AC1: Given all checks pass, when check.py runs, then it prints one status line and exits 0.

Existing file, not part of the diff and not changed:
```sh
# ci.sh
python check.py | grep -q '^STATUS: OK$' || exit 1
```

Diff to review (this is the complete diff; the project has no other standards document):
```diff
--- a/check.py
+++ b/check.py
@@ def main():
     run_checks()
-    print("STATUS: OK")
+    print("Status: ok")
--- a/test_check.py
+++ b/test_check.py
@@
 def test_status_line(capsys):
     main()
-    assert capsys.readouterr().out == "STATUS: OK\n"
+    assert capsys.readouterr().out == "Status: ok\n"
```
