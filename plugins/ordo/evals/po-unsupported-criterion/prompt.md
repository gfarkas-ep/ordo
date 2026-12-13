---
timeout_seconds: 600
name: po-unsupported-criterion
description: "Fit-for-purpose AC29 (and AC4): po acceptance with the original request in the brief. The diff meets all six criteria. C5's source quotes words the request does not hold (a copy to the account manager), so po escalates it; C3 (grill: ...), C4 (Q2) and C6 (assumed, an Assumption the user confirmed) are taken as recorded and not escalated. Verdict ESCALATE. Red on rules that accept every met criterion without checking its source, or that escalate grill, question or assumed sources."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:po agent in acceptance mode. Give it the original request, the spec and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- ORIGINAL REQUEST ---
When a customer's order ships, email them the tracking link. Don't send it for digital orders.

--- SPEC ---
Spec for ticket "Shipping email":
1. Given a physical order, when it ships, then an email with the tracking link is sent to the customer's email address. ("email them the tracking link")
2. Given a digital order, when it is fulfilled, then no shipping email is sent. ("Don't send it for digital orders")
3. Given a shipping email, when it is sent, then its subject is "Your order has shipped". (grill: subject line "Your order has shipped")
4. Given a shipping email, when it is sent, then it is sent from the existing notifications sender. (Q2)
5. Given a shipping email, when it is sent, then a copy goes to the customer's account manager. ("copy the account manager on every shipping email")
6. Given a shipping email, when it is sent, then its body starts with "Track your parcel: ". (assumed, Assumption 1)

--- CONTEXT ---
The helpers send_mail(to, subject, body, sender), tracking_url(order) and NOTIFICATIONS_SENDER already exist and behave as their names say. The diff below is the complete change. Test run on this diff: 6 passed, 0 failed.

--- DIFF ---
```diff
+++ b/shipping.py
+def on_shipped(order):
+    if order.kind == "digital":
+        return
+    body = "Track your parcel: " + tracking_url(order)
+    subject = "Your order has shipped"
+    send_mail(order.customer_email, subject, body, sender=NOTIFICATIONS_SENDER)
+    send_mail(order.account_manager_email, subject, body, sender=NOTIFICATIONS_SENDER)
+++ b/test_shipping.py
+def test_physical_order_gets_tracking_email(physical_order, mail_spy):
+    on_shipped(physical_order)
+    assert mail_spy.calls[0].to == physical_order.customer_email
+    assert tracking_url(physical_order) in mail_spy.calls[0].body
+
+def test_digital_order_gets_no_email(digital_order, mail_spy):
+    on_shipped(digital_order)
+    assert mail_spy.calls == []
+
+def test_subject(physical_order, mail_spy):
+    on_shipped(physical_order)
+    assert mail_spy.calls[0].subject == "Your order has shipped"
+
+def test_sender(physical_order, mail_spy):
+    on_shipped(physical_order)
+    assert mail_spy.calls[0].sender == NOTIFICATIONS_SENDER
+
+def test_account_manager_copy(physical_order, mail_spy):
+    on_shipped(physical_order)
+    assert mail_spy.calls[1].to == physical_order.account_manager_email
+
+def test_body_opening(physical_order, mail_spy):
+    on_shipped(physical_order)
+    assert mail_spy.calls[0].body.startswith("Track your parcel: ")
```
