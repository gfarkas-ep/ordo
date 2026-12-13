---
timeout_seconds: 1200
name: design-prototype-new-goal
description: "Fit-for-purpose AC34: the project CLAUDE.md records a prototype answer, next to an old ordo project_type_goal line for a different goal than the ROADMAP.md current goal. A Tier 2 run of ordo:refine must not ask the long-lived or prototype question again (the type is asked once per project, the goal line is ignored), and must go on to the grill. Red on rules that ask again for every new goal. Run with --scaffold; no Bash grant needed."
tags: [refine-read]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep]
---

Use the ordo:refine skill for the request below. Do not save any file.

REQUEST: Change the account schema: split the single `name` field in store.js into `first_name` and `last_name`, migrate the existing rows, and update the sign-in lookup in auth.js and the handlers in api.js to match.
