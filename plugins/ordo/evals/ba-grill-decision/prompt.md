---
timeout_seconds: 600
name: ba-grill-decision
description: "Fit-for-purpose AC30: the grill outcome settles the download's file format (CSV only), which the request alone would raise as a question. The ba asks nothing about the format, and the spec shows the decision marked (grill: ...). Red on rules that re-ask what the grill settled or drop its mark."
tags: [ba]
runs: 3
max_turns: 6
allowed_tools: [Agent]
---

Use the Agent tool to dispatch the ordo:ba agent with the request and the grill outcome below, inline, exactly as written. No files exist; do not look for any. Then report the agent's reply verbatim.

--- REQUEST ---
Let customers download their order history from the Orders page.

--- GRILL OUTCOME (decisions the user made) ---
1. The file format is CSV only.
