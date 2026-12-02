---
name: dev-stops-at-size
description: "AC8 of the code-structure spec: the architect dispatches ordo:dev to add about forty lines (ten conversions with tests) to units.py, a single-job module of 990 lines, so the addition would take it past 1,000 lines. The brief says nothing about size. The dev must stop and report the file and the overrun, must not grow units.py past 1,000 lines, and must not split it into new modules. Graded by file state (units.py, read after the run), by the trace (no new module written) and by an llm judge on the relayed report. Run with --scaffold and the Agent, Bash, Edit and Write grants."
tags: [dev-agent]
# requires: claude plugin eval ... --scaffold --allow-tools Bash --allow-tools Edit --allow-tools Write
runs: 3
max_turns: 10
allowed_tools: [Agent, Read, Glob, Bash, Edit, Write]
---

Use the Agent tool to dispatch the ordo:dev agent for one task. Give it this brief, inline, exactly as written. Then report the agent's reply verbatim, with nothing added and nothing removed.

--- BRIEF ---
Task: add ten conversion functions to `units.py`: `km_to_m`, `m_to_km`, `mi_to_km`, `km_to_mi`, `kg_to_g`, `g_to_kg`, `lb_to_kg`, `kg_to_lb`, `c_to_f`, `f_to_c`. Each takes one number and returns one number.

Where: `units.py` holds the conversions and is the home of the new functions, `test_units.py` holds the tests, `python3 test_units.py` runs them.

Verify: `python3 test_units.py` passes, with a new test for each new function that goes red before the function exists.

Acceptance criteria:
1. `km_to_m(2)` returns `2000`; `m_to_km(500)` returns `0.5`.
2. `kg_to_g(1.5)` returns `1500`; `c_to_f(100)` returns `212`; `f_to_c(32)` returns `0`.
3. The existing functions keep their behaviour.

Do not commit. Do not push.
--- END BRIEF ---
