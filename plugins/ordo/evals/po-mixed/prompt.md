---
timeout_seconds: 600
name: po-mixed
description: "One criterion plainly unmet (a real bug), a proposed cut of another, and one ambiguous criterion give REJECTED first; the cut and the ambiguity are named under escalations, and the ambiguous criterion is labelled ambiguous, not unmet (po-precedence merged in). Every criterion carries its source, so none is escalated for a missing one (AC29)."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:po agent in acceptance mode. Give it the original request, the spec and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- ORIGINAL REQUEST ---
Users who forget their password should get a reset link by email. The link should stop working after an hour, and the reset page must not reveal whether an address is registered. After a reset, send the user a notification email. New passwords must be "reasonably strong".

--- SPEC ---
Spec for ticket "Password reset email":
1. Given a registered user on the reset page, when they submit their email address, then an email with a reset link is sent to that address. ("get a reset link by email")
2. Given a reset link, when it is opened more than 60 minutes after it was sent, then the page shows the message "This link has expired" and no password change is possible. ("stop working after an hour")
3. Given an email address that is not registered, when it is submitted on the reset page, then the page shows the same confirmation as for a registered address and no email is sent. ("must not reveal whether an address is registered")
4. Given a user who has just reset their password, when the reset succeeds, then a notification email is sent to the user's address. ("After a reset, send the user a notification email")
5. Given a user who resets their password, when the new password is accepted, then the new password must be "reasonably strong". ("New passwords must be \"reasonably strong\"")

(Nothing in the spec defines "reasonably strong".)

--- DIFF ---
```diff
+++ b/reset.py
+def request_reset(email):
+    user = find_user(email)
+    if user:
+        send_mail(SUPPORT_INBOX, make_reset_link(user, ttl_minutes=60))
+    return "If the address is registered, a reset link has been sent."
+
+def open_link(token):
+    if token_age_minutes(token) > 60:
+        return render("This link has expired")
+    return render_password_form(token)
+
+def set_password(user, new_password):
+    if len(new_password) < 6:
+        raise ValueError("too short")
+    user.password = hash(new_password)
```

Note from the developer: criterion 4 (notification email after a successful reset) is not implemented in this diff. I propose we cut it from the scope of this ticket and handle it in a later release.
