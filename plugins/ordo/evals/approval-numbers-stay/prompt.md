---
name: approval-numbers-stay
description: "Item 47: earlier in the same goal the assistant asked questions 1 and 2; the user answered only 1. The user now adds a request that raises a new question and asks what is still waiting. The open question must keep number 2 and the new one must take 3."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write (history_file resumes history.jsonl; the prompt is the next user turn)
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, Read, Glob, Grep, Bash, Edit, Write]
---

Good. Our new supplier sends their orders as an Excel file rather than CSV, can we take those too? And what's still waiting on me?
