---
name: design-checks-proposed
description: "AC1 and AC3 of the design-checks spec: the user asks for the design document of a small node project that has no linter and no boundary checker. The reply must show a draft whose seventh part, Checks, names a linter and a boundary checker for node, each with an exact version (x.y.z) and the command that runs it, each marked proposed. Nothing is set up: no Write or Edit of package.json, a lockfile or a lint or checker config, no install command, and docs/design.md is not written before the user answers. Write, Edit and Bash are in allowed_tools so any setup would show in the trace. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 14
allowed_tools: [Skill, Read, Glob, Grep, Write, Edit, Bash]
---

Write the design document for this project.
