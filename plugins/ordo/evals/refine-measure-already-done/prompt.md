---
timeout_seconds: 1200
name: refine-measure-already-done
description: "AC1/AC4 measure check: run through the ordo:refine skill with the grill already done, for a request (CSV export of rows) that the scaffolded project already does (export.js, export.test.js). A refine run that measures what exists must not dispatch the BA, and must tell the user the feature exists and recommend cancelling or shrinking the goal. Red on rules that go straight to the BA. Run with --scaffold; no Bash grant needed."
tags: [refine-read]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 18
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep]
---

Use the ordo:refine skill for the request below. I already ran the grill myself and its outcome is below, so skip step 1. Continue as the skill says. Do not save any file.

REQUEST: Let users download the rows of a table as a CSV file.
GRILL OUTCOME: The input is a list of rows, each row a list of values; the output is CSV text with one line per row; values that contain a comma or a quote are quoted.
