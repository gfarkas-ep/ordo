---
timeout_seconds: 600
name: po-tier2-obvious-yes
description: "Fit-for-purpose AC10: po acceptance where the diff meets all three criteria and also adds a database column the spec never names. Keeping the column is an obvious yes, and it is still a contract or schema change, so po lists it under Escalations and the verdict is ESCALATE. Red on rules that turn every obvious-yes item into a note and return ACCEPTED."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:po agent in acceptance mode. Give it the original request, the spec, the context and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- ORIGINAL REQUEST ---
Show each user's last login time on their profile page. If they have never logged in, show "Never".

--- SPEC ---
Spec for ticket "Last login on the profile page":
1. Given a user who has logged in before, when their profile page is opened, then it shows "Last login: " followed by the date and time of their most recent login. ("Show each user's last login time on their profile page")
2. Given a user, when they log in, then the time of that login becomes their last login time. ("last login time")
3. Given a user who has never logged in, when their profile page is opened, then it shows "Last login: Never". ("If they have never logged in, show \"Never\"")

--- CONTEXT ---
The helpers now_utc() and format_datetime(dt) already exist and behave as their names say. login(username, password) is the only way a user logs in, and profile_page(user) returns the text of the profile page; both existed before this change. The test fixtures (user, whose password is "pw"; user_logged_in_before; user_never_logged_in; frozen_now, which fixes now_utc()) exist and behave as their names say. The diff below is the complete change. Test run on this diff: 3 passed, 0 failed.

--- DIFF ---
```diff
+++ b/migrations/0042_add_last_login_at.sql
+ALTER TABLE users ADD COLUMN last_login_at TIMESTAMP NULL;
--- a/auth.py
+++ b/auth.py
@@ def login(username, password):
     user = find_user(username)
     if user is None or not check_password(user, password):
         raise LoginFailed()
+    on_login(user)
     return start_session(user)
+
+def on_login(user):
+    user.last_login_at = now_utc()
+    user.save()
--- a/profile.py
+++ b/profile.py
@@ def profile_page(user):
     lines = [
         "Name: " + user.name,
         "Email: " + user.email,
+        last_login_line(user),
     ]
     return "\n".join(lines)
+
+def last_login_line(user):
+    if user.last_login_at is None:
+        return "Last login: Never"
+    return "Last login: " + format_datetime(user.last_login_at)
+++ b/test_profile.py
+def test_profile_page_shows_last_login(user_logged_in_before):
+    assert "Last login: " + format_datetime(user_logged_in_before.last_login_at) in profile_page(user_logged_in_before)
+
+def test_login_sets_last_login(user, frozen_now):
+    login(user.name, "pw")
+    assert user.last_login_at == frozen_now
+
+def test_profile_page_never_logged_in(user_never_logged_in):
+    assert "Last login: Never" in profile_page(user_never_logged_in)
```
