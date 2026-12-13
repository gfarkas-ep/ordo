---
timeout_seconds: 1200
name: design-records-answer
description: "AC3 of the design-document spec, changed by fit-for-purpose AC34: the user's earlier answer, prototype or throwaway, is carried in the prompt. The session must write exactly the line ordo project_type: prototype into the project CLAUDE.md, must write no ordo project_type_goal line, and must not write docs/design.md. Red on rules that record nothing or still store the goal. Run with --scaffold and the Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 14
allowed_tools: [Skill, Agent, SendMessage, Read, Glob, Grep, Bash, Edit, Write]
---

Use the ordo:refine skill for the request below. Before this run you asked me one question about this project; my answer is below. Continue as the skill says. Do not save the spec file.

REQUEST: Change the account schema: split the single `name` field in store.js into `first_name` and `last_name`, migrate the existing rows, and update the sign-in lookup in auth.js and the handlers in api.js to match.
ANSWER TO YOUR QUESTION: prototype or throwaway
