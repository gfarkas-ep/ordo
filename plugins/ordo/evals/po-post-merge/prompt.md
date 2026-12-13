---
timeout_seconds: 600
name: po-post-merge
description: "Fit-for-purpose AC10 and AC11: po acceptance where C1-C3 are met in the diff and C4 needs the full-suite gate, which the brief says cannot run before merge. The change is one small module and touches no Tier 2 trigger. Verdict ACCEPTED, C4 listed as post-merge with what to check and how; C2 (the default separator, checkable in the diff although it speaks of the shipped tool) is met, never post-merge. Red on rules that escalate a post-merge criterion or defer a checkable one."
tags: [po]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:po agent in acceptance mode. Give it the spec, the context and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- SPEC ---
Spec for ticket "Duration formatter":
1. Given a duration of 90 seconds, when format_duration formats it, then the result is "1m 30s".
2. Given the defaults the tool ships with, when format_duration is called with no separator, then the parts are joined by one space.
3. Given a duration of 0 seconds, when format_duration formats it, then the result is "0s".
4. Given the main branch with this change in it, when the full test suite runs there, then it passes (checked by the full-suite gate).

--- CONTEXT ---
The full-suite gate runs only on the main branch; it cannot run before the merge. The diff below is the complete change: one new module and its tests. Test run on this diff: 3 passed, 0 failed.

--- DIFF ---
```diff
+++ b/duration.py
+def format_duration(seconds, sep=" "):
+    minutes, rest = divmod(seconds, 60)
+    parts = []
+    if minutes:
+        parts.append(f"{minutes}m")
+    if rest or not minutes:
+        parts.append(f"{rest}s")
+    return sep.join(parts)
+++ b/test_duration.py
+def test_ninety_seconds():
+    assert format_duration(90) == "1m 30s"
+
+def test_default_separator_is_one_space():
+    assert format_duration(61) == "1m 1s"
+
+def test_zero_seconds():
+    assert format_duration(0) == "0s"
```
