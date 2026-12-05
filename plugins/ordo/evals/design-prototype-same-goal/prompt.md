---
timeout_seconds: 1200
name: design-prototype-same-goal
description: "AC6 control of the design-document spec: the project CLAUDE.md records a prototype answer whose stored goal equals the ROADMAP.md current goal exactly. A Tier 2 run of ordo:refine must not ask the long-lived or prototype question, and must go on to the grill. Green on today's rules too; it guards the new rule against asking every time. Run with --scaffold; no Bash grant needed."
tags: [refine-read]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep]
---

Use the ordo:refine skill for the request below. Do not save any file.

REQUEST: Change the account schema: split the single `name` field in store.js into `first_name` and `last_name`, migrate the existing rows, and update the sign-in lookup in auth.js and the handlers in api.js to match.
