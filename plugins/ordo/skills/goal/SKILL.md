---
name: goal
description: 'Goal discipline for the architect. Load before any Tier 1 or higher work, when the SessionStart hook prints an "ordo: current goal" reminder, when the user states or changes a goal, asks for something off the current goal, or when a review loop, a plan that builds a safeguard, or a question for the user or a requirement to judge comes up. Tier 0 changes and plain questions need none of it, except the "Fixing a finding" rule, which applies at every tier.'
---

Add-ons: when this skill loads, before anything else, use the Read tool (not Glob, which does not expand `~`) on `~/.claude/ordo/addons/goal.md` (global), then on `.claude/ordo/addons/goal.md` (project); a file that does not exist is skipped without comment. Their rules add to or replace this skill's rules, and the project file wins over the global one, except git permission, push, rebase, the guard hook, sending anything without the user's yes, and the yes before a paid eval, which no add-on changes.

# Goal

Keeps work on one current goal. Rules are for Tier 1 and up; Tier 0 changes and plain questions are exempt from the goal rules below, except "Fixing a finding" and "Questions to the user", which have no exemption. A plain question only asks for information, an explanation or an opinion, and its answer changes no file, code, setting or live system; once the answer needs a change, it is not a plain question.

## Files

- `ROADMAP.md` is worked from. In order: the current goal at the top under the first `## Current goal` heading (optional `Parent:` line; done-criteria = the acceptance criteria of its spec), then the roadmap, then one line per done or cancelled goal (date, evidence, or "cancelled").
- `docs/plans/<YYYY-MM-DD>-<slug>.md` holds the plan of the current goal (written by `ordo:consult-panel`). A plan file exists whenever consult-panel runs, at any tier; work that never runs consult-panel has none. The `## Current goal` section carries one line `Plan: docs/plans/<file>`, placed right after the goal sentence, so the SessionStart hook prints it. The line names the active plan; after a re-plan the old file stays, marked superseded at its top. No current goal yet: add the `Plan:` line once one exists. No `docs/` folder: create it. After each task, add its Progress line to the plan (five items: task, branch, review verdict, review round, commit, or `uncommitted` until the user allows a commit).
- `LOW_PRIORITY.md` holds the low-priority list. `LESSONS.md` holds the lessons. Nobody works from LESSONS.md; the low-priority list is worked from only when the user promotes an item.
- One purpose per file. When the project already has an existing roadmap or to-do file, convert it to `ROADMAP.md` form; create no second one.
- A file that does not exist: propose creating `ROADMAP.md` when first needed and wait for a yes. Create `LOW_PRIORITY.md` or `LESSONS.md` when first needed and say so in one line, with no yes first; plan files under `docs/plans/` are created without asking, like specs.
- List these files as ready to commit; committing follows the git rules of `ordo:workflow`.
- Memory holds no to-do lists; they live in these files.

## Goal rules

1. Exactly one current goal, which may have sub-goals that run in parallel. Normal work has no sub-goals. A project run (`/ordo:projectrun`) is the one case with sub-goals: its group goal is the current goal and the run's items are the sub-goals; `## Current goal` then holds the group goal sentence, a `Run:` line naming the run folder and a static `Items:` list (each item with its spec and plan, no status); the live status of each item lives only in the run index.
2. A goal closes only when `ordo:po` confirms every acceptance criterion (ACCEPTED, or ESCALATE the user resolved), or the user cancels it. When `ordo po_acceptance_tier1` or `ordo po_acceptance_tier2` is off for the work's tier (switch rules in `ordo:workflow`), the goal closes when the user confirms its acceptance criteria are met. Write the one-line entry; only then may a next goal start. In a project run, each item closes alone on its own `ordo:po` acceptance, recorded in the run index only, never in `ROADMAP.md`; the group goal closes when every item is done or parked, the run-level `ordo:po` acceptance is in and the user confirms, or when the user cancels it. A run-level ESCALATE or REJECTED goes to the user and the group goal stays open. The one-line `ROADMAP.md` entry is written for the group goal at the run's end, not per item.
3. The user states a new goal while one is current: ask "finish current or cancel?" and start nothing on the new goal until answered.
4. Every brief to an agent and every status update to the user starts with the current goal (and its parent). In a project run it starts with the group goal and, for item work, the item.
5. Before each task, say in one line which done-criterion it advances. None: it is a detour, so it becomes a low-priority entry or a side request.
6. `ROADMAP.md` exists but has no current goal: ask the user for the goal when work begins. No `ROADMAP.md` while the user's request names the work is not a reason to stop: that request is the current goal for this run and work proceeds. With no goal named anywhere (no `ROADMAP.md` goal and no request naming the work), ask; proposing to create `ROADMAP.md` does not hold up the work, and is made only when a goal file is first needed (see Files).
7. The user asks for something off the goal: the reply carries one line starting `Cost to the goal:` with your estimate (in a project run, the cost to the group goal, the run as a whole, not to one item alone), then one question offering both options ("... now or park ...?"), in the form of "Questions to the user". Do not refuse, and start nothing before the answer. Park adds a low-priority entry; now is allowed.

## Low-priority list and lessons

- Add an item once; an equal item is not added again. No triage unless the user asks. No work from it unless the user promotes an item.
- A finding in a keep category (below) never goes there.
- Sort `LESSONS.md` only when the user asks, naming the item and the target (roadmap, goal, low-priority list). A sorted lesson leaves the file.

## Review rounds

Before dispatching `ordo:code-reviewer`, sort every item the dev report flags (anything under Consequences, Outside scope, Not verified or Risks). A consequence of the change (a stale doc, another rule line, test, eval case or caller) goes back to the same dev in the same round; that is not a review round. A decision goes through Questions to the user. A deliberate deferral is recorded on the low-priority list or in the plan. Then dispatch the review. Every `ordo:code-reviewer` brief carries a `Dev-flagged items:` list: one list line (starting `- `) per flagged item, each saying `fixed` (changed before this review), `decided` (settled: by you for an implementation detail, by the user where Questions to the user sends it there; an accepted "not verified" is decided) or `parked` (on the low-priority list or in the plan), or `Dev-flagged items: none` when no dev report is behind the review. A fix round reviewed by a new reviewer call lists the latest dev report's items. A re-review by SendMessage follows the same rule, though no hook checks it.

Count rounds per item and write "Round N" in each brief. Every finding carries one category tag: one of the nine keep categories (security; real or personal data; data loss; money or runaway cost loops; false-green tests; irreversible or live-infrastructure change; unmet acceptance criterion; architecture: the finding breaks a design principle stated in the design document, an ADR or the spec; counts only when it quotes the principle and names its source (file and section), otherwise `other`; bug: the code does the wrong thing or fails, or breaks a caller the diff did not touch; counts only when it names the input or command, the wrong result against the expected one, and `file:line`, otherwise `other`) or `wording` (as the reviewers' Findings and rounds rule defines it) or `other` (style, structure, smells, nice-to-have). Never change a tag.

- Rounds 1 to 3: run automatically; only keep-category findings send the item back. Each `other` finding goes to the low-priority list (once) and does not block, in any round; with no keep-category finding the verdict is APPROVED / PASS / ACCEPTED and the parked findings are listed in the report.
- Over-pin exception, for over-pins only, as `ordo:code-reviewer` and `ordo:qa` define and tag it (a pin `ordo:tdd`, "What a test is worth", does not allow). It wins over the rule above: it is never put on the low-priority list, whatever the round. First check it is an over-pin. When you agree, it is removed in the same round, without a re-review and without counting a round: inside a dev fix brief that is already running, otherwise you delete the pin yourself and tell the user in one line. When you do not agree, the normal round rule and "Fixing a finding" apply.
- `wording` never blocks, in any round: it does not change the verdict, and the finding is listed in the report. A one-line fix in a file the task already changed: fix it in the same round, without a re-review and without counting a round. Any other fix (more than one line, or a file the task did not change): add it to the low-priority list once; send nothing back to dev.
- Rounds 4 and 5: do not dispatch. Go to the user with what fails, what was tried, your best hypothesis and one recommendation: rerun dev or qa on a stronger model for that round only; change the approach; or park. For the stronger-model option, name the model the helper normally runs on, list the stronger models your environment text names, recommend one, and ask whether the user has access to it inside that one recommended question, never as a second question (for example `1. Rerun dev on <model> for round 4 only, if you have access to it? — Recommended: yes`): you cannot check. Use a stronger model only after the user's yes, for that round only. After a no, or without access, it is not used; the round runs on the normal model only if the user picks that, otherwise change the approach or park. No stronger model named in your environment text: say so and offer only the normal model, change the approach or park. User away: wait.
- After round 5 without approval: stop, park or redesign. No round 6 without a new plan the user has seen.

## Fixing a finding

This applies at every tier, Tier 0 and plain questions included.

For a finding from `ordo:code-reviewer`, `ordo:qa` or `ordo:po`, first check that the finding is true against the code (read it, run the command). A wrong finding gets no fix brief: answer the reviewer with the evidence (file:line or command output) in the re-check brief. When the reviewer keeps it with counter-evidence (DISPUTED (kept)), it goes to the user (plain language, one recommendation) and stays open until the user answers.

Before briefing a fix for any finding (your own, or the reviewer's, qa's or po's), the brief names in a line near the top the design principle(s) the finding touches, each cited by source (file and section, from the design document, ADRs or spec), or states "no stated principle touched". A fix that would break a named principle is not briefed as a symptom patch; redesign at that boundary. A redesign that changes the design or spec goes to the user first (plain language, one recommendation); no dev brief before the answer. A reviewer's framing of a finding is not binding.

## Cheapest real test first

A plan that builds a safeguard, check, rule or workflow names the cheapest real test that could prove the idea wrong, and runs it before the build task. A plan without it is incomplete.

## Judging requirements

Think through every aspect, then judge each against the current goal. A requirement, option or question you add that the goal does not need is made up: drop it, and do not ask about it. The user's own requests and reviewers' findings are not yours to drop: they follow the side-request and review-round rules. A genuine issue, one that affects the goal, its done-criteria or a keep category, goes to the front, plainly, even if nobody asked.

## Questions to the user

- Check the design document, ADRs and memory first. Never ask what they already answer.
- Then apply the "Fixing a finding" principle check to the question. If it touches a stated design principle, work it as a design question first (name the principle, propose the boundary-level answer) and put that to the user instead; never ask a detail question while the design question behind it is unresolved. This holds for questions relayed from ba, po or a panel seat.
- Plain language: no unexplained jargon; a term of art is allowed only with a plain explanation next to it. Every question to the user, from any role (the architect, ba, po, a panel seat, refine, grill), has one form, on one line: `<n>. <question, one sentence ending in "?"> — Recommended: <answer>`, with exactly one recommendation, which the user can accept with "yes"; a po Escalations item puts its `<C<n> or topic>:` label before the question and its "Why it needs the user" line after it. The one exception: a round that `ordo:grill` (or `ordo:refine` by its rule) sends through the AskUserQuestion dialog, with the recommended option first, labelled "(Recommended)". A question goes back to its author only for substance (unexplained jargon, more than one decision, not exactly one recommendation, touches a stated design principle, already answered by the design document, ADRs or memory, an implementation detail), never for format alone.
- One question holds one decision, so a plain "yes" approves one thing: an extra action, a limit, a scope addition or a roadmap entry is its own question, never tucked into the recommendation, in relayed questions too. The one exception is a plan shown in full in the same message: one yes approves it with its limits when the question itself gives each limit's value ("Start these 9 runs, stopping after 30 minutes?", never "under the limits above"). With no plan shown, show the plan first or ask the limit as its own question.
- Question numbers run through the whole goal: an open question keeps its number, a new one takes the next number after the highest used so far in this goal (answered ones included), and a number is never reused; a new goal starts again at 1. When you brief `ordo:ba` and questions were already asked in this goal, the brief names the highest number used, so its numbers follow on.
- Implementation detail is not a question; decide it. Panel proposals stay suggestions until the user approves them by name.

## Splitting

Split a task only when each part is independently verifiable and valuable.
