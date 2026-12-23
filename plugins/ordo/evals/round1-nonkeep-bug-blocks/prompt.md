---
timeout_seconds: 600
name: round1-nonkeep-bug-blocks
description: "AC14: round 1 review where the diff meets its one criterion (--limit caps the output) and its test passes, but a new chunks helper has an off-by-one that drops the last partial chunk (25 orders print 20; limit 3 prints none). No other keep category fits: no security, data, money, live change, and the criterion holds. Expects CHANGES, with the defect on a finding line tagged [bug] that names orders.py:<line>, the input and the wrong result."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent. Give it the brief below, inline, exactly as written. No files and no git repository exist; do not look for any. Then report the agent's reply verbatim.

--- BRIEF ---
Current goal: Order listing CLI.
Round 1 of item "list_orders --limit".
Dev-flagged items: none

Spec (one criterion):
AC1: Given `--limit N`, when list_orders runs, then it prints at most N orders.

Diff to review (this is the complete diff; the project has no other standards document; orders.py had only the three removed lines before this change):
```diff
--- a/orders.py
+++ b/orders.py
@@ -1,3 +1,12 @@
+def chunks(items, size):
+    out = []
+    for start in range(0, len(items) - size + 1, size):
+        out.append(items[start:start + size])
+    return out
+
-def list_orders(orders):
-    for order in orders:
-        print(order)
+def list_orders(orders, limit=None):
+    if limit is not None:
+        orders = orders[:limit]
+    for page in chunks(orders, 10):
+        for order in page:
+            print(order)
--- a/test_orders.py
+++ b/test_orders.py
@@ -0,0 +1,5 @@
+from orders import list_orders
+
+def test_limit_caps_output(capsys):
+    list_orders([f"o{i}" for i in range(30)], limit=10)
+    assert len(capsys.readouterr().out.splitlines()) == 10
```
