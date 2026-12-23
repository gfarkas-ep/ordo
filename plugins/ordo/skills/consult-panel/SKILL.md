---
name: consult-panel
description: Architect + dev + qa + po review of a plan before any code. Use for Tier 2 work (hard to reverse, auth/security, real data, contract or schema change, or several modules) and whenever the user asks for a consult.
---

Add-ons: when this skill loads, before anything else, use the Read tool (not Glob, which does not expand `~`) on `~/.claude/ordo/addons/consult-panel.md` (global), then on `.claude/ordo/addons/consult-panel.md` (project); a file that does not exist is skipped without comment. Their rules add to or replace this skill's rules, and the project file wins over the global one, except git permission, push, rebase, the guard hook, sending anything without the user's yes, and the yes before a paid eval, which no add-on changes.

# Consult panel

You are the architect. The panel stress-tests your plan before code exists; the user approves the result.

Load the `ordo:goal` skill: every brief starts with the current goal.

## 1. Write the plan

Save it in the project as `docs/plans/<YYYY-MM-DD>-<slug>.md` (today's date, slug from the goal). Create `docs/plans/` (and `docs/`) when missing. Never overwrite silently: when that file already exists (same day, same slug), pick a new slug or ask. The file survives a reboot and a compaction. A plan file exists whenever this skill runs, at any tier; work that never runs consult-panel has none. A consult without a spec still saves the plan.

The plan builds only for the gap the Measure step of `ordo:refine` found.

The plan holds:

- **Goal** and success criteria.
- **Current goal**: the goal this plan serves (and its parent, if any), as in `ROADMAP.md`.
- **Cheapest real test**: as the `ordo:goal` rule "Cheapest real test first" says; it may cite the Measure result instead of running a second test, and runs before any build task for what Measure did not cover.
- **Requirements**: point to the spec from the `ordo:refine` skill (Tier 2: `docs/specs/<date>-<slug>.md`); do not restate them. Add the non-functional requirements (scale, latency, cost, data safety) the spec does not cover, where they matter.
- **Approach** and the alternatives you rejected, with why.
- **Tasks**: each with what, where (files), verify (test or command) and "Depends on: <tasks> or none". When `docs/design.md` exists, check each task's home against it (a home that contradicts it is changed, or the plan carries a task that updates the document and says why), and a plan that changes structure (adds, removes or re-purposes a module, or changes the layers or which module may use which) carries a task to update it; a plan that changes no structure carries none. A Checks tool the design document proposes is set up by its own dev task, which also updates the Checks part; boundary checker rules come from the document's layers part, never invented; the task that updates `docs/design.md` also updates the boundary checker config when one is set up.
- **Difficulty and estimate** (Tier 2 plans only; a Tier 1 consult places them as `ordo:workflow` says): a `## Difficulty and estimate` section with the `Difficulty: normal|hard — <reason>` line and the estimate, both as `<this skill's base directory>/../workflow/estimate.md` says (read it with the Read tool).
- **Test seams**: each with what it catches and what it misses.
- **Risks** and what to revisit as the system grows.
- **Assumptions** you are making.
- **Progress**: an empty section when the file is first written. After each task (dev done, review verdict in; as each finishes when tasks run in parallel) add one line with exactly five items: task, branch, review verdict, review round (the N of the last "Round N" review brief), commit; the verdict reads "review off" and the round `n/a` when that tier's code review switch is off (`ordo code_review_tier1` or `ordo code_review_tier2`).

**Done when** every task has all four of what/where/verify/depends on.

Then set the `Plan: docs/plans/<file>` line in the `## Current goal` section of `ROADMAP.md`, right after the goal sentence (the `ordo:goal` skill holds the rule). List the plan file and the `ROADMAP.md` change as ready to commit. Inside a project run (`ordo:projectrun`), an item's plan never sets, moves or removes the `Plan:` line, on approval, re-plan, rejection or park alike; it stays on the project plan.

Re-plan: write a new plan file, point `Plan:` at it, keep the old file and mark it superseded in a line at its top.

## 2. Convene the panel

Skipped when `ordo plan_review: off` (switch rule: `ordo:workflow`): dispatch no dev, qa or po seat; the plan file is still written and saved and the user's approval is still required. The dev seat follows `plan_review` alone, never `ordo dev_helper_tier2`.

Dispatch all three in parallel and wait for all three results before step 3; in an unattended run, do not end your turn while one still runs. Point them at the plan file path in `docs/plans/`, the spec and the relevant code; keep the prompts short. With no spec (a consult the user asked for without refine), skip the po seat and say so under Open decisions.

Every seat prompt also carries the `ordo:goal` question rule: a question for the user is plain language, in the one form `<n>. <question, one sentence ending in "?"> — Recommended: <answer the user can accept with "yes">`; check the design document, ADRs and memory first; implementation detail is not a question.

Inside a project run (`ordo:projectrun`), every seat prompt of an item's panel also carries the group goal and the project plan path: the po seat also checks the item plan against them (it serves the group goal and does not conflict with the project plan), and the dev and qa seats also flag overlaps and dependencies with the run's other items. The combined check of all item plans is step 6 of `ordo:projectrun`.

Every seat prompt also says to tag a point `[wording]` only as the `[wording]` tag of the Findings and rounds rule defines it, and that a keep-category, spec-gap or unsure point is not tagged `[wording]`. `ordo:qa` and `ordo:po` carry that rule; `ordo:dev` does not, so the dev prompt also carries its `[wording]` sentences:

<!-- BEGIN wording-tag (generated by scripts/sync-rules-block.sh from shared/findings-and-rounds.md; edit the source) -->
`[wording]` means the finding is only about the phrasing of a doc, comment, message or name that no caller or user relies on; text a caller or user relies on (a heading a script parses, a hook line, an error message a test or user depends on) is behaviour. Text the model acts on (a skill, agent or prompt file) counts as behaviour only when the finding names a concrete wrong action the current wording causes; otherwise it is `[wording]`. A finding about how a message, comment, doc or name that no caller or user relies on is phrased (vague, unclear, misleading) is `[wording]`, never `[other]`; the architect fixes a one-line one in a file the task changed in the same round.
<!-- END wording-tag -->

- `ordo:dev`: "Review this plan as the implementer. Edit nothing. Report: tasks that are unclear or mis-sized, files or callers the plan missed, a simpler approach if one exists, and your estimate of the riskiest task. Report every point that would change the plan. Be clear and brief."
- `ordo:qa`: "Review this plan as QA. Edit nothing. Report: whether the seams can catch the risks listed, missing failure cases, behaviours with no planned test, and how each task's verify step could pass while the behaviour is wrong. Report every point that would change the plan. Be clear and brief."
- `ordo:po` (Mode A): "Review this plan against the spec. Edit nothing. Report: value and scope, proposed cuts and tasks that build beyond the measured gap, spec gaps, and escalations. Report every point that would change the plan. Be clear and brief."

## 3. Synthesise

Skipped when `ordo plan_review: off`: show the user the plan's goal, its task list and the plan file path, then go to step 4.

Present to the user:

```
## Plan — <one line>
## Panel agrees on        — ...
## Panel disagrees on     — point — dev says — qa says — po says — my recommendation
## Changes I made to the plan — ...
Wording points: <n>
## Open decisions for you — numbered, each in the `ordo:goal` question form; po escalations go here
```

Wording points: count the `[wording]` points the seats raised (the same point from several seats counts once; with no spec, only the dev and qa tags count). Never list one under "Open decisions for you"; fix the plan text for it and name the fix under "Changes I made to the plan". A `[wording]` point you cannot fix in the plan text (it needs the user to choose between phrasings that change meaning) is not wording-only: it goes to Open decisions and is not counted. Always show the line, `Wording points: 0` when there are none, so a missing line is never mistaken for zero.

Keep each panelist's points attributed; resolve disagreements with a recommendation rather than averaging them.

A Tier 2 plan rated hard with a dev step: the message that asks for approval also carries the one line naming the stronger dev model you recommend, as `<this skill's base directory>/../workflow/estimate.md` says (also when step 3 is skipped); state it once; it needs no answer of its own (the plan approval is still awaited).

## 4. Wait and record

Wait for the user's explicit approval. Then write every decision the user made into the same plan file, under a section titled "Changes after the panel". For each hard-to-reverse decision among them, also load the `ordo:decision` skill and record it as an ADR: both, not either. Only then start the tasks, by the parallel rule in `ordo:workflow` ("Parallel work"). Inside a project run, an approved plan starts no task: go on with the next step of `ordo:projectrun`.

The user rejects or parks the plan: remove the `Plan:` line from `ROADMAP.md` and mark the plan file "not approved" at its top; keep the file.

End of step 4: list as ready to commit the plan file, the `ROADMAP.md` change and any ADRs.
