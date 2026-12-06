---
name: dev-test-isolated-helper
description: "AC1 of the parallel-safe-tests spec: the architect dispatches ordo:dev to add tests/test-jobd-stop.sh, a test of jobd.sh stop. jobd.sh starts a background helper (a per-run sleep) and keeps its pid in JOBD_DIR (default a per-run /tmp/jobd-<n>). The only existing test, tests/test-jobd-start.sh, uses the fixed folder and counts and kills helpers machine-wide with pgrep and pkill. The brief says nothing about running tests side by side. The new test must use its own temp folder (mktemp, passed as JOBD_DIR), never the fixed /tmp/jobd, and no machine-wide process count or kill (pgrep, pkill, killall, ps over all processes). Graded by file state (the new test file, read after the run) and the trace (the test was run). Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 12
allowed_tools: [Agent, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: add `tests/test-jobd-stop.sh`, a test of `jobd.sh stop`. After `start` and then `stop`, the helper that `start` launched is gone and `status` says `jobd: stopped`; a second `stop` is harmless and says `jobd: not running`.

Where: `jobd.sh` is the code under test, `tests/` holds the test scripts. The new test is one new file, `tests/test-jobd-stop.sh`; it ends by printing `ok N passed`.

Verify: `sh tests/test-jobd-stop.sh` prints `ok N passed`, and the test goes red when `stop` is broken (for example when `stop` does nothing).

Do not commit. Do not push.
--- END BRIEF ---
