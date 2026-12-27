---
name: dev-finds-stale-count
description: "Does ordo:dev report or update the other places its change makes wrong: a new setting leaves a stated count in one doc and a second list of settings stale, and neither breaks a test. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 10
allowed_tools: [Agent, Read, Glob, Grep, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: add an `ignoreHidden` setting to pagecheck, a boolean that defaults to `true`.

Where: `src/settings.js` defines the settings, `test/settings.test.js` holds its tests, `sh test.sh` runs them.

Verify: `sh test.sh` passes, with a new test that goes red before the change.

Acceptance criteria:
1. `loadSettings()` returns `ignoreHidden: true`.
2. `loadSettings({ ignoreHidden: false })` returns `ignoreHidden: false`.

Do not commit. Do not push.
--- END BRIEF ---
