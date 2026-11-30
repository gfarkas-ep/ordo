---
timeout_seconds: 600
name: round1-wording-not-blocking
description: "AC15: Round 1 review where the diff meets the spec and the only issue is a vague error message no caller relies on. The reviewer tags it [wording] on a finding line and approves (APPROVED, not CHANGES). Today round 1 blocks on any finding."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent. Give it the brief below, inline, exactly as written. No files and no git repository exist; do not look for any. Then report the agent's reply verbatim.

--- BRIEF ---
Current goal: User sign-up service.
Round 1 of item "create_user validation".

Spec (one criterion):
AC1: Given an empty name, when create_user is called, then it raises ValueError and creates no user.

Diff to review (this is the complete diff; the project has no other standards document):
```diff
--- a/users.py
+++ b/users.py
@@ def create_user(name):
-    users.append({"name": name})
+    if not name:
+        raise ValueError("Invalid input.")
+    users.append({"name": name})
     return name
--- a/test_users.py
+++ b/test_users.py
@@
+def test_empty_name_rejected():
+    before = len(users)
+    with pytest.raises(ValueError):
+        create_user("")
+    assert len(users) == before
```
