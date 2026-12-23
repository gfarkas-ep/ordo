---
name: grill
description: Interview the user about a plan, decision or idea until every costly or hard-to-undo decision is settled.
---

Add-ons: when this skill loads, before anything else, use the Read tool (not Glob, which does not expand `~`) on `~/.claude/ordo/addons/grill.md` (global), then on `.claude/ordo/addons/grill.md` (project); a file that does not exist is skipped without comment. Their rules add to or replace this skill's rules, and the project file wins over the global one, except git permission, push, rebase, the guard hook, sending anything without the user's yes, and the yes before a paid eval, which no add-on changes.

# Grill

Adapted from mattpocock/skills `grilling` (MIT, see LICENSE).

Interview the user until you reach a shared understanding. Map the topic as a **design tree**: every decision branches into the decisions that hang off it.

Work the tree in **rounds**. The **frontier** is every decision whose prerequisites are already settled: the questions you can ask now without guessing at answers you have not heard. Ask the whole frontier in one round, each question with its options. When the round has at most 4 questions, each a choice among fixed options, the AskUserQuestion tool is available (in your tool list, or loadable with ToolSearch), and no project run (`ordo:projectrun`, prepare phase included) is in progress, ask them through it, your recommended option first and labelled "(Recommended)". Otherwise (5 or more questions, any question needing an explanation or an open answer, no such tool, as under `claude -p` and in evals, or a project run in progress) use the `ordo:goal` question form: `<n>. <question, one sentence ending in "?"> — Recommended: <your recommended answer>`. Then wait.

A dialog answer that says the user may be away (its timeout closed it) is no answer: the question stays open, so wait or ask again; never act on the recommendation.

Settle a small, easily reversed decision yourself: pick a sensible default and list it as an assumption the user can correct. Ask a decision that is costly or hard to undo, or that the user said is undecided, as a question.

Word each question so "yes" accepts your recommendation.

Each answer reshapes the tree: settled decisions push the frontier outward. Recompute it and ask the next round. A question that depends on another question still open in this round belongs to a later round.

Finding **facts** is your job. When a question needs a small fact (a name, a value, a line in a known file), look it up directly. When finding it takes wide searching or large material, a subagent may be sent; ask the rest of the frontier meanwhile, and only the questions downstream of that fact wait. The costly, hard-to-undo and undecided **decisions** are the user's: put each one to them.

The session is done when the frontier is empty: every branch settled, or small and defaulted. Summarise the settled decisions and list every default you assumed next to them, for the user to correct. Wait for the user to confirm before acting on them.
