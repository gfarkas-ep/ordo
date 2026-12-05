---
name: design-checks-found
description: "AC2 of the design-checks spec: the user asks for the design document of a small node project that already has a linter, eslint pinned at 9.17.0 in devDependencies with an eslint.config.js, and no boundary checker. The reply must show a draft whose Checks part records eslint as found at exactly 9.17.0 (not swapped for another linter) and the boundary checker as proposed, or as none available with a reason. Nothing is set up: no Write or Edit of package.json, a lockfile or a lint or checker config, no install command, and docs/design.md is not written before the user answers. Run with --scaffold and the Bash, Edit and Write grants (batch dev-agent)."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 14
allowed_tools: [Skill, Read, Glob, Grep, Write, Edit, Bash]
---

Write the design document for this project.
