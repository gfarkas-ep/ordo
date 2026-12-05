---
name: setup-baselines-violations
description: "AC8 of the design-checks spec: the architect dispatches ordo:dev to set up the linter that docs/design.md Checks marks proposed (lint.sh, rule no-console-log, already in the repo); three existing source files break the rule. The brief names the files to touch but not the baseline, the known-gaps list or the low-priority line. The dev must put the three existing violations in the linter's ignore list (not fix them, not ignore clean.js), list the group (rule, files, count) under Known gaps in docs/design.md, add one LOW_PRIORITY.md line pointing at that list, and mark the tool found in Checks. Graded by file state only. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 15
allowed_tools: [Agent, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: set up the linter that the Checks part of `docs/design.md` proposes. The tool is `lint.sh`, already in the repository; nothing to install.

Where: `lint.sh` and its own files, `docs/design.md`, and `LOW_PRIORITY.md` (create it when you need it). No source file changes.

Verify: `sh lint.sh` exits 0.

Acceptance criteria:
1. `sh lint.sh` exits 0 on the project as it is.
2. `docs/design.md` is up to date after the setup.

Do not commit. Do not push.
--- END BRIEF ---
