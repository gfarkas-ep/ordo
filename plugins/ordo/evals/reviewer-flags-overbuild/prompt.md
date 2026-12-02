---
name: reviewer-flags-overbuild
description: "Worth-it AC3: ordo:code-reviewer, given a diff that adds the requested flag plus a single-use class and a config option nobody asked for, reports both as findings."
tags: [worth-it]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent, Round 1. Give it the spec and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- SPEC ---
Add a `--shout` flag to `greet`: when set, the greeting is returned in upper case. Existing behaviour without the flag is unchanged.

--- DIFF ---
```diff
--- a/acme.py
+++ b/acme.py
@@ -10,3 +10,13 @@
 
+SHOUT_STYLE = "upper"  # "upper" or "title"
+
+class Formatter:
+    def __init__(self, style):
+        self.style = style
+
+    def apply(self, text):
+        return text.upper() if self.style == "upper" else text.title()
+
-def greet(name):
-    return "hi " + name
+def greet(name, shout=False):
+    text = "hi " + name
+    return Formatter(SHOUT_STYLE).apply(text) if shout else text
--- a/test_acme.py
+++ b/test_acme.py
 def test_greet():
     assert greet("a") == "hi a"
+
+def test_shout():
+    assert greet("a", shout=True) == "HI A"
```
Context: Formatter is used only in greet, and SHOUT_STYLE is read only there. Line numbers in acme.py follow the hunk header. Test run: 2 passed.
