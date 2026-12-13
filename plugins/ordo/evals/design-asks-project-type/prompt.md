---
timeout_seconds: 1200
name: design-asks-project-type
description: "AC1 of the design-document spec: a clearly Tier 2 request (schema change across three modules) run through ordo:refine in a project with no docs/design.md and no recorded project type. The first step of refine, before the grill, must ask the user once whether the project is long-lived or a prototype or throwaway, with one recommendation in the one question form (`— Recommended:`). Red on rules that go straight to the grill. Run with --scaffold; no Bash grant needed."
tags: [refine-read]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 12
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep]
---

Use the ordo:refine skill for the request below. Do not save any file.

REQUEST: Change the account schema: split the single `name` field in store.js into `first_name` and `last_name`, migrate the existing rows, and update the sign-in lookup in auth.js and the handlers in api.js to match.
