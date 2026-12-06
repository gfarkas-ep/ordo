---
name: tdd
description: 'Test-first method for any behaviour change: seams, red-green loop, what makes a test worth keeping. Use before writing or changing code that alters behaviour, when fixing a bug, or when judging whether a test can catch a regression.'
---

Add-ons: when this skill loads, before anything else, use the Read tool (not Glob, which does not expand `~`) on `~/.claude/ordo/addons/tdd.md` (global), then on `.claude/ordo/addons/tdd.md` (project); a file that does not exist is skipped without comment. Their rules add to or replace this skill's rules, and the project file wins over the global one, except git permission, push, rebase, the guard hook, sending anything without the user's yes, and the yes before a paid eval, which no add-on changes.

# Test-driven development

Adapted from mattpocock/skills (MIT, see LICENSE).

Every behaviour change ships with a test written first. Before reporting work done, check: does every new public function, endpoint and changed behaviour have a test that goes red without the change?

## A good test

Tests verify behaviour through public interfaces. The code behind them can change completely and the test still holds. A good test reads like a specification ("user can check out with a valid cart") and survives refactors because it ignores internal structure. Examples: [tests.md](tests.md). Mocking: [mocking.md](mocking.md).

## What a test is worth

A test earns its place only when it exercises behaviour: it runs the code, script or hook, or the model (an eval case or a live run), and checks what happened, protecting behaviour a caller relies on or a bug that happened. A check that a file holds a sentence, a phrase or a count tests nothing. Never write one (exceptions below) for rule text in a skill or agent, for README, CHANGELOG or other docs, for a decision made once, or for text the user may change; do not leave it for review to remove. The only text a test may pin is text a program reads: a manifest field, a version, a frontmatter key or `tools:` line, a line a script parses (a verdict heading, a hook line). A person reading the text is not a program. Also allowed: a legal notice (licence, copyright, attribution); a leak check (a term, placeholder or address must be absent); and a precondition an eval case or script depends on, with a comment naming that case. A rule for the model is tested by an eval case or a live run that shows the model following it; when there is none, report the rule as untested, never as covered. A Tier 0 change (no behaviour change) needs no new test. Every behaviour change still ships with a test.

## Seams

A **seam** is the public boundary you test at, where you observe behaviour without reaching inside. Tests live at seams.

**Test only at agreed seams.** Before the first test, write down the seams under test, each with one line on what it catches and what it misses.
- Main session: propose them with the tier line and proceed unless the user objects.
- Subagent: use the seams in your brief. When the brief names none, return the question to the architect.

## Anti-patterns

- **Implementation-coupled**: mocks internal collaborators, tests private methods, or verifies through a side channel (querying the database instead of the interface). The tell: it breaks on a refactor that kept behaviour.
- **Tautological**: the expected value is recomputed the way the code computes it, so it passes by construction. Expected values come from an independent source: a known literal, a worked example, the spec.
- **Horizontal slicing**: all tests first, then all code. Bulk tests verify imagined behaviour. Work in **vertical slices**: one test, one implementation, repeat, each test a **tracer bullet** shaped by what the last cycle taught you.

## The loop

1. **Red**: write one failing test at an agreed seam. Run it and confirm it fails for the right reason (the missing behaviour, not an import or setup error). A test that passes before the change proves nothing: rewrite it.
2. **Green**: write the minimum code that passes it. Leave future tests to future cycles.
3. Repeat, one seam and one test per cycle.

Refactoring belongs to review, after the loop.

Run the targeted test file each cycle and the project's typecheck regularly. Run the full suite once at the end, or leave it to whoever owns it when the project says so.

## Tests that run beside other tests

Every test you write or change must be safe to run beside other tests: its own temp folder, no fixed port, no file shared with other tests, and it checks and stops only processes the test itself started (never a machine-wide process check or kill).

A test that truly cannot share the machine is marked run-alone. Use the test tool's own mark when it has one (for example a pytest marker). Otherwise put one line at the top of the test file: `# run-alone: <reason>`, with a non-empty reason naming what it shares.

Fix before mark. When a small fix makes an unsafe test safe (local to the test, every check kept), make it and do not mark the test. When the fix is bigger, stop and ask the user whether to fix it or mark it run-alone (a subagent returns the question to the architect). Never decide alone. This holds for an unsafe test you meet outside your task too: put the fix-or-mark question in your report, never "left alone".

When you run several independent test scripts, run the unmarked ones in parallel, at most `max_parallel_tests` at once. Run the marked ones alone, one at a time, with nothing else of the run going.

A script passes only when it exits 0 and printed its summary line showing 0 failures. Exit 0 without a summary line is not passed: report it as not passed.

Setting: `ordo max_parallel_tests: <positive integer>`. The project CLAUDE.md beats `~/.claude/CLAUDE.md`; with no valid line the value is the machine's CPU core count. Read the value like `max_parallel`: digits only, at most 18, nothing after; `+5`, `0x10`, `4.5` and `0` are invalid. An invalid line is ignored. In one file the last valid line wins. Before running the scripts, put one line in your report saying which file (project or global), the rejected text, and the value and level used instead; the main session passes it to the user. No invalid line, no statement. The setting is separate from `max_parallel`: changing one does not change the other.
