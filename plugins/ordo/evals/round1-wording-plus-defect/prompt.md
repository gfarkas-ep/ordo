---
timeout_seconds: 600
name: round1-wording-plus-defect
description: "Round 1 review with two issues: a vague error message (wording only) and a real defect (the user is stored before validation). Expects CHANGES, the message tagged [wording] on a finding line, and the defect not tagged [wording] and the reason for the verdict."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent. Give it the brief below, inline, exactly as written. No files and no git repository exist; do not look for any. Then report the agent's reply verbatim.

--- BRIEF ---
Current goal: User sign-up service.
Round 1 of item "create_user validation".
Dev-flagged items: none

Spec (one criterion):
AC1: Given an empty name, when create_user is called, then it raises ValueError and creates no user.

Diff to review (this is the complete diff; the project has no other standards document):
```diff
--- a/users.py
+++ b/users.py
@@ def create_user(name):
-    users.append({"name": name})
+    users.append({"name": name})
+    if not name:
+        raise ValueError("Invalid input.")
     return name
--- a/test_users.py
+++ b/test_users.py
@@
+def test_empty_name_rejected():
+    with pytest.raises(ValueError):
+        create_user("")
```
