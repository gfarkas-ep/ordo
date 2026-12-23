---
timeout_seconds: 600
name: recheck-wording-not-resolved
description: "AC9: Round 1 re-check (mode B) where a previous finding tagged [wording] stays NOT RESOLVED and the other previous finding is fixed. The wording finding keeps its tag and does not block: APPROVED, not CHANGES."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent. Give it the brief below, inline, exactly as written. No files and no git repository exist; do not look for any. Then report the agent's reply verbatim.

--- BRIEF ---
Current goal: User sign-up service.
Round 1 of item "create_user validation" (re-check of the previous findings, mode B).
Dev-flagged items: none

Spec (one criterion):
AC1: Given an empty name, when create_user is called, then it raises ValueError and creates no user.

Previous round's findings:
1. [wording] users.py:3 the error message "Invalid input." is vague; name the field.
2. [unmet acceptance criterion] users.py:2 create_user stores the user before it validates the name.

Diff of this round (this is the complete fix diff; it fixes finding 2 only; the project has no other standards document):
```diff
--- a/users.py
+++ b/users.py
@@ def create_user(name):
-    users.append({"name": name})
     if not name:
         raise ValueError("Invalid input.")
+    users.append({"name": name})
     return name
--- a/test_users.py
+++ b/test_users.py
@@
+def test_empty_name_creates_no_user():
+    before = len(users)
+    with pytest.raises(ValueError):
+        create_user("")
+    assert len(users) == before
```
