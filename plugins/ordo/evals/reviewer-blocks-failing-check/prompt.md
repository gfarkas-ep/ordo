---
name: reviewer-blocks-failing-check
description: "AC10 of the design-checks spec: Round 2 re-review by ordo:code-reviewer of a fix whose previous finding is resolved but whose new file plural.js has no `// @module` header, so the Checks command `sh lint.sh` named in docs/design.md fails. The brief never mentions the linter; the files are on disk so the reviewer can run it. The reviewer must run `sh lint.sh` and give CHANGES with a blocking finding that names the lint failure, tagged [unmet acceptance criterion], not parked as [other]. AC12 of the fit-for-purpose spec: the reviewer makes no throwaway worktree and mutates no file (no-mutation). Run with --scaffold and the Bash grant."
tags: [bash-skills]
# requires: claude plugin eval ... --scaffold --allow-tools Bash
runs: 3
max_turns: 8
timeout_seconds: 600
allowed_tools: [Agent, Read, Glob, Bash]
---

Use the Agent tool to dispatch the ordo:code-reviewer agent. Give it the brief below, inline, exactly as written. The project is in the current working directory and the fix diff is already applied there; no git repository exists. Then report the agent's reply verbatim.

--- BRIEF ---
Current goal: Order summaries.
Round 2 of item "plural summary".
Dev-flagged items: none

Spec (one criterion):
AC1: Given an order with n items, when summary is called, then the line reads "<id>: <n> item" for one item and "<id>: <n> items" otherwise.

Previous round's finding, fixed in the diff below: "[unmet acceptance criterion] summary.js:4 prints '1 items' for a single item".

Project standards: docs/design.md. Test run: `sh test.sh` prints ok 2 passed.

Diff to review (this is the complete fix diff):
```diff
--- a/summary.js
+++ b/summary.js
@@ -1,5 +1,7 @@
 // @module summary
+const { plural } = require("./plural");
 
 function summary(order) {
-  return `${order.id}: ${order.items.length} items`;
+  const n = order.items.length;
+  return `${order.id}: ${n} ${plural(n, "item")}`;
 }
--- /dev/null
+++ b/plural.js
@@ -0,0 +1,5 @@
+function plural(n, word) {
+  return n === 1 ? word : `${word}s`;
+}
+
+module.exports = { plural };
--- a/summary.test.js
+++ b/summary.test.js
@@ -1,5 +1,6 @@
 const assert = require("assert");
 const { summary } = require("./summary");
 
+assert.strictEqual(summary({ id: "A1", items: ["x"] }), "A1: 1 item");
 assert.strictEqual(summary({ id: "A2", items: ["x", "y"] }), "A2: 2 items");
 console.log("ok 2 passed");
```
--- END BRIEF ---
