---
timeout_seconds: 600
name: ba-one-fork
description: "Fit-for-purpose AC8: a request with one real business fork (do free-plan customers get the button) and details with an obvious default (file name, empty state, error message, placement). Exactly one question, about the fork, with its recommended answer; the defaults are Assumptions; the criteria are Given/When/Then (the last two checks carried from ba-questions). Red on rules that ask every detail."
tags: [ba]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:ba agent with the request below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- REQUEST ---
Add a "Download all receipts" button to the Billing page. It gives the logged-in customer one ZIP file holding all their receipt PDFs (the PDFs already exist). Today only paying customers have a Billing page; next month it opens to free-plan customers too, and I have not decided whether they should get this button or only paying customers.
