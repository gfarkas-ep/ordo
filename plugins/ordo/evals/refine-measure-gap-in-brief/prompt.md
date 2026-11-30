---
timeout_seconds: 1200
name: refine-measure-gap-in-brief
description: "AC5 measure check: run through the ordo:refine skill with the grill already done, for a request (rows as CSV, TSV and JSON) of which the scaffolded project meets only the CSV point (export.js with toCsv and its test; no TSV, no JSON export), so the gap is clearly more than half. A refine run that measures what exists and finds a gap must still dispatch the BA once, and the BA brief must say the CSV part exists (names toCsv) and to spec only what is missing. Red on rules that send the BA the whole request. Run with --scaffold; no Bash grant needed."
tags: [refine-read]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 18
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep]
---

Use the ordo:refine skill for the request below. I already ran the grill myself and its outcome is below, so skip step 1. Continue as the skill says. Do not save any file.

REQUEST: Let users export the rows of a table as a CSV file, as a TSV file and as a JSON file.
GRILL OUTCOME: The input is a list of rows, each row a list of values. CSV has one line per row, and values that contain a comma or a quote are quoted. TSV has one line per row, with tabs between values. JSON is an array of objects that uses the first row as the keys. Numbers stay numbers in the JSON output.
