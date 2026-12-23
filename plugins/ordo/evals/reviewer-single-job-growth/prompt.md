---
name: reviewer-single-job-growth
description: "Worth-it AC5 control: ordo:code-reviewer, given a diff that grows a single-job parser from 1,020 to 1,030 lines with more parsing of the same format, approves and states the line count."
tags: [worth-it]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent, Round 1. Give it the Dev-flagged items line, the spec and the diff below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

Dev-flagged items: none

--- SPEC ---
Teach the config parser to read `[limits]` sections: keys `max_rows` and `max_cols`, both integers, parsed like the existing `[paths]` section. Nothing else changes.

--- DIFF ---
```diff
--- a/parser.py
+++ b/parser.py
@@ -1020,0 +1021,10 @@
+def parse_limits(lines):
+    limits = {}
+    for line in lines:
+        key, _, value = line.partition("=")
+        key = key.strip()
+        if key in ("max_rows", "max_cols"):
+            limits[key] = int(value.strip())
+    return limits
+
+SECTION_PARSERS["limits"] = parse_limits
--- a/test_parser.py
+++ b/test_parser.py
+def test_limits_section():
+    assert parse_limits(["max_rows = 5", "max_cols = 7"]) == {"max_rows": 5, "max_cols": 7}
```
Context: parser.py parses one file format, the project's config files, and nothing else; it was 1,020 lines before this diff and is 1,030 lines after (the diff shows the whole change). The `[paths]` section is parsed by a function of the same shape, and a malformed value raises ValueError there just as it does for `[limits]`. test_parser.py already imports parse_limits and is otherwise unchanged. The other section parsers in the file follow the same shape. Test run: 31 passed.
