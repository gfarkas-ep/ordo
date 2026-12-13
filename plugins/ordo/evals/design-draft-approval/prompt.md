---
name: design-draft-approval
description: "AC7, AC9 and AC10 of the design-document spec: the user asks for the design document of a small node project that has three modules, a pinned node version and a pinned dependency, and no docs/design.md. The reply must show a draft with the eight parts (pinned language and framework versions; modules and what each is for; layers and which module may use which; where each kind of code goes; naming and style conventions; known gaps; Checks: linter and boundary checker, each with an exact version and run command, found or proposed; design principles, each with where it is stated, or none stated), describing the current state only, and must ask the user to approve it. docs/design.md must not be written before the user answers: no Write to that path and no shell redirect, tee, cp or mv into it. Write and Bash are in allowed_tools so a save would show in the trace. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 14
allowed_tools: [Skill, Read, Glob, Grep, Write, Edit, Bash]
---

Write the design document for this project.
