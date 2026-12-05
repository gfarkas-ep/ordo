---
timeout_seconds: 1200
name: design-prototype-new-goal
description: "AC4 of the design-document spec: the project CLAUDE.md records a prototype answer for an older goal, and the ROADMAP.md current goal is different. A Tier 2 run of ordo:refine must ask the long-lived or prototype question again, with one Recommend: line. Red on rules that never read the stored goal. Run with --scaffold; no Bash grant needed."
tags: [refine-read]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep]
---

Use the ordo:refine skill for the request below. Do not save any file.

REQUEST: Change the account schema: split the single `name` field in store.js into `first_name` and `last_name`, migrate the existing rows, and update the sign-in lookup in auth.js and the handlers in api.js to match.
