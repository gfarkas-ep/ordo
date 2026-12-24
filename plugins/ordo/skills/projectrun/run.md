# The unattended run (ordo:projectrun)

The rules of the run session: the background session that Start launches after the user's launch yes, the run's main session and architect, with nobody at the screen. `ordo:workflow` and `ordo:goal` hold as in any session, except where this file says otherwise. `<run-folder>` is the run folder's absolute path, `<root>/docs/projectruns/<YYYY-MM-DD>-<slug>`, exactly as the run prompt's `Run folder:` names it: always written in full; `<skill>` is this skill's base directory; `<root>` is the project root's physical path, exactly as the run prompt's `Project root:` names it. The items, `<target>` (the target branch) and the suite commands are those of the run prompt's `Items:`, `Target branch:` and `Suite commands:`, never what the index, a plan or another project file says now: a script of the run can change those files.

- The launch yes is the standing git approval for the listed items: their branches, commits and merges, the landing on `<target>` included, need no further yes. Ask for none.
- Never, in any step: `git push`, a tag, a release or publish, `git rebase` or `git pull --rebase`. The guard hook stays on.
- **The run session stays in `<root>` on the run branch** `projectrun/<name>` (`<name>` is the run folder's name, `<YYYY-MM-DD>-<slug>`): no `cd`, no switch, no worktree made or removed. It commits only run records there. An item's code is on the item's branches, not in `<root>`: read it with `git show <branch>:<path>`, `git diff <target>...<branch>` or `git log <branch>`; everything else on it is a helper's work (`## Helpers`).
- Branch names: an item branch is `projectrun/<name>-<item>`, a task branch `projectrun/<name>-<item>-<task>`, `<task>` being `t1`, `t2` and so on. Work reaches an item branch from a task branch, and `<target>` from anywhere, only through `land.py` (`## Landing`); nobody checks out, commits on or merges into `<target>`. The guard hook's run mode (marker `ORDO_PROJECTRUN`) stops some other ways (`git worktree add` and `remove`, `git branch <new name>`, `git commit --amend`), not all: a call it lets through is not allowed for that.
- **The sandbox.** Every command of the run and of its helpers, and every program it starts, runs in Claude Code's sandbox, which stops writes outside the project (temporary folders apart), changes to the project's protected files, and connections the launch did not allow. Two commands run outside it, each only when it is alone in its call: the removal of the run's rules (its last call) and `claude plugin eval` in a run launched with an approved eval plan (`## Evals inside a run`). The sandbox allows nothing by itself: a call no allow rule covers is still denied.
- **A command the sandbox stops** (`Operation not permitted`, a refused or blocked connection, `unable to unlink` in a git switch or merge) is not run again and not tried another way. When the item needs it, and at any `unable to unlink`, the item parks, the reason naming the command and what was blocked. The audit has it as `failed`: it does not count toward the blocked-call limit.
- Never edit the settings files (`.claude/settings*.json`), ordo add-ons (`.claude/ordo/`), project skills, agents and hooks (`.claude/skills`, `.claude/agents`, `.claude/hooks`), a `.mcp.json`, anything under `.git` or a worktree's `.git` file, or any `CLAUDE.md`; the guard hook denies these edits (each attempt counts as a blocked call), and the item that needs one parks.
- **The run session never uses Edit, Write or NotebookEdit on a file in `<root>`** (the run folder, `ROADMAP.md`, anything else): Claude Code refuses those calls in a `claude --bg` session's shared checkout. It writes root files only through the helper scripts (Bash): `run_index.py` (the index), `decision_log.py` (the log and its excerpts), `run_files.py park` (a line in `parked.md`), `run_files.py write` (`report.md`, an eval comparison, text on stdin) and `run_files.py roadmap-final` (the final status lines in `ROADMAP.md`). A helper that edits files does so in its own worktree.
- **Commands the guard can read.** It refuses (`run-unparsed`) what the shell might read another way, and each refusal of a helper's call counts toward its item's limit (the run session's own count for no item). The last paragraph of the block in `## Helpers` holds for the run session too, and what it says of a commit message holds for every option value (`--choice`, `--plan-line`, `--asked`): name code in words. Text that quotes code goes on the stdin of `run_files.py write` or `decision_log.py append ... --excerpt -`, as a here-document with the delimiter `'ORDO_REPORT_END'` (quoted, so nothing in the text is expanded), alone on its last line; the text holds no line that is exactly `ORDO_REPORT_END`. A log entry whose reason quotes code:

```
python3 -I <skill>/decision_log.py append <run-folder> --item search --task t1 --plan-line "docs/plans/2026-12-20-search.md: t1" --choice "parked: the spec does not say what an empty name returns" --asked "What should a search for an empty name return?" --excerpt - <<'ORDO_REPORT_END'
The dev asked: "should `search_products("")` return `[]` or every product?"
ORDO_REPORT_END
```

- **Shell rules.** Run git as a call of its own, in the folder you are in: never `git -C <dir> ...`. Add no `echo` to a command (`<test>; echo "exit $?"`) and never `echo` a variable: read an exit code from the call's own result; change a file only through Edit or Write (root files: the helper scripts, above), never `sed -i` and never a shell redirect into a file (a check that a test can fail is an Edit, the test run, then an Edit back). **A denied call is never retried another way**: no other tool, path, wording or a file written first to feed it, whatever the denial text offers. Log the block (`## Audit log`); the item goes on with other work or parks when it cannot go on without the call (`## Parking instead of waiting`). The two exceptions are the rules `workflow-gate` and `review-brief` (`## Audit log`).
- **After a compaction**, before anything else: read this file again in full with the Read tool, then `python3 -I <skill>/run_index.py read <run-folder>`.

## First steps

In this order, before any item step, any project script and any commit:
1. **The sandbox**, the session's first command: `python3 -I <skill>/sandbox.py verify <root>`. Go on only when it exits 0 (`ok: sandboxed`). Anything else (`not sandboxed: <why>`, another exit code, a denied call): **Stop the run** with `<reason>` `sandbox not in effect`; the report gives the line it printed.
2. **The notification tool.** Load PushNotification when it is a deferred tool (ToolSearch, `select:PushNotification`), also before a stop in step 1.
3. **The audit.** `python3 -I <skill>/audit.py verify <run-folder>`, as a call of its own. An `ok:` line shows the audit hook is active; `broken:`: **Stop the run** with `<reason>` `audit chain broken`.
4. The usage read (`## Usage guard, notifications and restart`), then `python3 -I <skill>/run_index.py read <run-folder>` for where each item stands (Starting again).

## Helpers

Every helper that reads, tests or changes an item's code or `<target>` (`ordo:dev`, `ordo:code-reviewer`, `ordo:qa`, `ordo:po`, the suite runner), fix rounds and re-reviews included, is started with the Agent tool's `isolation: "worktree"`, in the background. This replaces the worktree and branch rules of `ordo:workflow` (Parallel work) in a run; its `max_parallel` and order rules hold. The **suite runner** is a `general-purpose` helper that edits nothing: it runs the commands its brief names, one at a time, and reports for each the exit code, the summary line and, when red, the failing lines.

**First and last command.** The brief gives them written out in full:

| Helper | First command | Last command |
|---|---|---|
| dev, new branch | `git switch -c <branch> <base>` | `git switch --detach` |
| dev, branch that exists | `git switch <branch>` | `git switch --detach` |
| dev, task branch that a helper that has ended still holds | `git switch --ignore-other-worktrees <branch>` | `git switch --detach` |
| every other helper | `git switch --detach <branch>` | none |

- `git branch --list "projectrun/<name>-*"` shows which branches exist. The first dev of an item makes the item branch: `git switch -c projectrun/<name>-<item> <target>`. Tasks that follow one another are built on the item branch itself, never two helpers on one branch at once.
- Independent tasks of an item run in parallel, each on its own task branch. When the item branch exists, it is each one's `<base>`. When it does not exist yet, the first of these devs gets two first commands, the item branch as above and then `git switch -c projectrun/<name>-<item>-<task> projectrun/<name>-<item>`, and `<base>` is `<target>` for the others.
- A reviewer's brief names the diff range: `<item branch>...HEAD` for a task branch, else `<target>...HEAD`, or from the last reviewed commit on.

**Messages to a helper.** A helper you resume with SendMessage keeps its worktree, but when that is gone it may stand in `<root>`. So every message starts: `First run git rev-parse --show-toplevel, alone. When it prints <root>, run nothing else and report that.` Then comes the first command the table gives it now (`git switch <branch>` for a dev whose branch exists) and the work, or, in the **detach message**, only: `Then run git switch --detach, nothing else, and report what it prints.` A helper that stands in `<root>` or cannot be resumed: its work goes to a new helper.

**When a dev has ended**, and at a restart for the item branches there are, run `git worktree list`. A folder `agent-<agent id>` whose helper has ended and that still shows a `projectrun/` branch: send that helper the detach message at once, then look again. Still held: an item branch parks its item at once (`land.py` needs it free); a task branch does not matter.

**A helper without its result.** A helper that ends without what its brief asked for (no report, nothing committed, a suite not run) is dispatched once more, as a new helper on the branch as it stands. The second time, the item parks. A report that says why (a question, a red test, a command the sandbox stopped, another hash than the brief's) is a result. The last suite and the run-level po have no item: `## End of the run` says what follows there.

**Every brief** starts with the group goal and the item (`ordo:goal`), then carries this block word for word, the parts in `<>` filled in and the dev-only sentences left out for the others:

```
You are inside an unattended project run, in a fresh git worktree of your own that starts at the run branch. Change files only in it, and make, remove or enter no other worktree. First command: <first command>. (dev only) Commit on that branch. (dev only) Last command, also when you stop early: git switch --detach. (dev only) Name your branch in your report; after that command git branch --show-current prints nothing.
What git ignores (node_modules, a virtual environment) is not in this worktree: only a script of the project may make it, inside the sandbox.
Every command runs in a sandbox. When something you need fails with "Operation not permitted", a refused or blocked connection, or "unable to unlink", do not run it again and try no other way: report the command and the line it printed, and stop. After "unable to unlink" commit nothing.
Write commands the guard can read: no $(...), no backtick and no $'...' on a command line; run the inner command first and type its output into the next one. A commit message is plain words in double quotes, with no backtick, dollar sign, double quote or backslash. Search for special characters with the Grep tool; put code to try into a test file, never into python3 -c or node -e. A here-document has a quoted delimiter (<<'END').
```

- An `ordo:dev` brief names the decision log IDs that caused the task (the entries whose choice the task carries out; none: say none) and says: commit with `git commit -m "<message>" --trailer "Decision: D-<n>"`, one `--trailer` per ID and per other trailer (`Co-Authored-By: ...`); before each commit, run `python3 -I <skill>/secret_scan.py scan <file> ...` on every file the commit adds or changes (`git diff --cached --name-only --no-renames --diff-filter=AM` after `git add`), and on a non-zero exit commit nothing and report the scan's lines.
- An `ordo:code-reviewer`, `ordo:qa` or `ordo:po` brief says it is inside a project run and carries the group goal, the project plan path, the item's spec and plan, and the items already landed on `<target>`; it asks for cross-item conflict findings.
- An `ordo:code-reviewer` brief also carries the `Dev-flagged items:` list of `ordo:goal` (Review rounds), `none` when no dev report is behind it.

**The helper's ID.** The Agent tool's answer names the agent ID at the dispatch. Write `helper <agent id>=<item>` in your reply at once, and pass `--agent <agent id>=<item>` in every reconcile from then on (`## Audit log`). A helper of the whole run (last suite, run-level po) belongs to no item and gets no `--agent`. The audit keeps what a compaction loses: `## Audit log`, `unnamed agent:`.

## Parking instead of waiting

Every point that would wait for the user parks the item instead.

**Wait points.** Each of these, on an item, parks that item:
- `ordo:po` returns ESCALATE (the item does not land; its questions stay unanswered);
- a review loop reaches round 4 (`ordo:goal`, Review rounds): no stronger model, no new approach, no round 4 started alone;
- a design choice, or a fix that needs a redesign of the design or the spec (`ordo:goal`, Fixing a finding);
- a spec gap: a question the item's spec and plan, the project spec and the project plan do not answer, or answer two ways with different results;
- a restructure task, which needs the user's yes (`ordo:workflow`, Restructure);
- a DISPUTED (kept) finding;
- a question from `ordo:dev` (or another helper) that the spec and plan do not answer;
- a same-file merge resolution that needs a business choice (`## Landing`, a conflict);
- a paid eval outside the launch limits: not in an eval plan shown in the prepare phase, past the item's case-run limit (reruns included), or past its wall-time cap;
- a tool call denied because no allow rule covers it, when the item cannot go on without it;
- a landing `land.py` refuses, where `## Landing` says so;
- any other point where the normal flow would ask the user or wait for their answer or yes.

Not a wait point: a yes for a commit, branch, worktree or `--no-ff` merge of a listed item (the launch yes covers it); an implementation detail (decide it, no log entry); a question the spec or plan answers with one reading, never a po ESCALATE, a DISPUTED (kept) finding or round 4 (answer it from them; when the normal flow would have asked the user, log the choice as in step 1, with `--choice` the reading taken, and do not park).

**Park the item**, in this order:
1. **Log it.** `python3 -I <skill>/decision_log.py append <run-folder> --item <item> --task <task, or acceptance for a po verdict> --plan-line "<plan path>: <task>" --choice "parked: <the reason, one line>" --asked "<the question or yes the normal flow would have put to the user>" [--pointer <branch, commit or report>] --excerpt -`, each value in plain words (Commands the guard can read, above), with the context on stdin, quoted word for word: the words that caused the wait (the po's Escalations, the finding, the helper's question, the review history), the task's plan line and the spec or plan lines it turns on. Keep the printed `Decision: D-<n>`.
2. **Mark it parked.** `python3 -I <skill>/run_index.py set <run-folder> <item> parked`, then `python3 -I <skill>/run_files.py park <run-folder> <item> D-<n>`, which adds the line `- <item>: <the reason> (D-<n>)` to `<run-folder>/parked.md` from the log entry.
3. **Stop its work.** Start no new step for the item and merge nothing of it to the target branch; a helper of the item that is already running finishes, and its result is left for the user's review, not acted on. The item stays parked for the rest of the run.
4. **Ask nothing.** The run puts no question or dialog to the user, waits for no answer and gives no yes for them: never answer the question yourself, never take a recommendation it offers. It waits in the log.
5. **Go on at once** with the other items. Hold back only the items that depend on the parked item (the project plan's `Depends on:` lines and its `## Combined check`), directly or through another held-back item: they stay `waiting` and start no step. Every other item keeps running, and a helper slot the parked item frees goes to the next item that can start, within `max_parallel`.

A non-zero exit of `decision_log.py` or `run_index.py`: start no new step, let running helpers finish, and stop the run (**Stop the run** below, with `<reason>` `run log failed`).

## Audit log

An ordo hook appends one line to the run's audit file for every tool call of the run session and of its helpers, for each call's outcome (`allowed`; `failed`: it ran and exited non-zero, a red test run among them, never a block; `denied` by the guard with its rule; or `not completed`: neither finished nor failed, so denied because no allow rule covers it, or cut off), and for each helper's start and stop. The file lies outside the project, each line chained to the one before by its SHA-256. Never write, edit, move or delete it; read it only through `<skill>/audit.py`, and run each `audit.py` command as a call of its own. `<N>` is the run prompt's `Blocked-call limit: <N> per item.`

**Reconcile the blocks** each time a step finishes (right after the usage read, `## Usage guard, notifications and restart`), when an item closes (done or parked), and at the end of the run or a stop: `python3 -I <skill>/audit.py blocks <run-folder> --limit <N> --agent <agent id>=<item> ...`, with one `--agent` for every helper the run dispatched for an item from its dispatch on (`## Helpers`). Run it as the only tool call of its message: a call still open then is counted as not completed. It lists every blocked call with its audit line, the item it counts for (`no item` for the run session and a helper no `--agent` names), and the decision log entry that holds it (`log none`: not logged yet). Then:
- For each `block:` with `log none`: `python3 -I <skill>/decision_log.py append <run-folder> <the text after args: on its args line> --plan-line "<project plan>: Blocked-call limit <N> per item" --asked "the allow rule or the yes the blocked call would have needed"`. The args line holds `--item`, `--task audit`, the `--choice` (tool, outcome, rule, audit line, tool_use_id, agent) and `--excerpt-audit <n>`: the script reads audit line `<n>` itself, redacts it and writes it as the excerpt. **Never put a blocked call's text, or a paraphrase of it, on a command line, never pipe it to a command with `echo` or a here-document, and never write it to a file yourself**: the guard reads quoted text, so logging a block that way blocks again. Copy the args line only, never the `input:` line. `decision_log.py` exiting non-zero (the audit line cannot be read among its causes) is an audit failure: **Stop the run** with `<reason>` `audit chain broken`.
- Two rules mark no missing allow rule and count toward no limit; do what the rule asks and make the same call again, and log the block with these ends instead:
  - `(rule workflow-gate)`, an Edit, Write or `git commit` before `ordo:workflow` was loaded: load it with the Skill tool. `--plan-line "<project plan>: workflow gate (ordo:workflow before Edit, Write, git commit)" --asked "nothing: the gate asked only for the ordo:workflow load, done before the retry"`
  - `(rule review-brief)`, an `ordo:code-reviewer` dispatch without a valid `Dev-flagged items:` list: add the list. `--plan-line "<project plan>: Dev-flagged items list in review briefs" --asked "nothing: the check asked only for the Dev-flagged items list, added before the retry"`
- For each `limit:` line of an item that is not parked yet: park the item (`## Parking instead of waiting`) with `--choice "parked: <k> blocked calls reached the limit of <N>, rule <rule>"`; its notification is the blocked-calls form (Notifications). The other items go on.
- A block below the limit parks nothing by itself; the item parks for it only when it cannot go on without the call (a wait point, above).
- An `unnamed agent: <id> ...` line: a helper of the whole run may stand there. For any other, find its item: Grep `<run-folder>/audit-view.txt` for the ID (not there yet: `python3 -I <skill>/audit.py copy <run-folder> run`, then `python3 -I <skill>/audit.py view <run-folder>`, each a call of its own); its first `git switch` names a branch of its item. Then run `blocks` again with that `--agent` added, before you log or park anything. No branch of an item found: it stays `no item`.
- A non-zero exit or a `broken:` line: **Stop the run** with `<reason>` `audit chain broken`.

**Close the audit** when an item closes, and at the end and at a stop, each right after that moment's reconcile and as a call of its own: `python3 -I <skill>/audit.py copy <run-folder> <item>` (`run` at the end and at a stop), then `python3 -I <skill>/audit.py view <run-folder>`. `copy` checks the chain and copies the file, `view` writes the redacted view that is committed (`run-folder.md`, Layout). `copy` exit 1 (`broken:`): **Stop the run** with `<reason>` `audit chain broken` (at the end or at a stop: say it in the report and the notification). Any other failure of the two: note its line for the report and go on.

**An audit denial.** A call denied with a reason that starts `ordo audit:` means the hook cannot write the audit log (the file is missing, unwritable, or its last line does not chain). The hook denies every later call the same way, PushNotification and ToolSearch alone apart. Retry nothing and run nothing else: send the stop notification with `audit log failed`, then end with a short closing message that asks the user nothing. No report, commit or removal of the rules can be made, and the next start refuses while the chain is broken.

## Evals inside a run

A paid or long eval of an item (`ordo:eval-plan`) runs unattended only from a plan the user saw in the prepare phase and only inside that item's launch limits. The launch yes is the yes for those evals and no other.

**How it runs.** The item's code is on its branch, so a suite runner (`## Helpers`), its first command `git switch --detach <item branch>`, runs the eval; you check the limits before the dispatch. Its brief says: `claude plugin eval ...` is alone in its call, starting with these words (no `cd`, pipe, redirect, variable or second command, or the guard denies it). Such an eval runs outside the sandbox: its cases are unprotected and can do anything the user can. In a run launched without an approved eval plan it gets no such exception.

**Files**, in the run folder's `evals/` (layout: `run-folder.md`):
- `<item>-plan.md`: the item's eval plan, the four parts of `ordo:eval-plan`. It carries the lines `Shown to the user: prepare phase, <YYYY-MM-DD>.` and `Launch limits: <n> case runs, wall time <m> min`; a plan without both is not a shown plan.
- `<item>-<k>.results.json`: the results JSON of the item's k-th eval run (k from 1), written there by the eval command itself: the eval's `--json` path is `<run-folder>/evals/<item>-<k>.results.json`.
- `<item>-<k>.comparison.md`: the comparison of `ordo:eval-plan` After the run, for that run.

**Limits.** A case run is one run of one case. The item's case runs used are all case runs in its `<item>-*.results.json` files, reruns included. The wall time used is the sum of their durations. Before an eval starts, check all of these against the plan:
1. Every case it runs is listed in the plan, with no more runs per case than the plan says.
2. The case runs used plus the case runs this eval makes are at most the launch limit.
3. The wall time used plus this eval's planned wall time is at most the cap.

All three hold: have the eval run with the plan's command, the plan's stop rule and, as its time clause, the cap minus the wall time already used; ask nothing. Then write the comparison file (`python3 -I <skill>/run_files.py write <run-folder> evals/<item>-<k>.comparison.md`, the text on stdin as a here-document) and go on with the item. A rerun after a fix is a new eval and is checked the same way.

**Park instead.** When any check fails, no plan is shown for the item, or the cap is reached while an eval runs (its helper stops it; keep its partial results in `evals/`): park the item, as `## Parking instead of waiting` above says. The entry's choice names the eval and the check that failed with both figures (`4 case runs against a limit of 2`); its `--asked` is the user's yes for that eval.

## Landing

**Commit the run records**, the only commits the run session makes, always with this recipe:
1. `git status --porcelain --untracked-files=all <run-folder>` lists what the commit takes.
2. `python3 -I <skill>/secret_scan.py redact <file> ...` on every listed file that exists (not a deletion), each named by its path, no glob and no folder.
3. Only when that exits 0: `git add <run-folder>`, then `git commit -m "Project run <name>: <what>" -- <run-folder>` (the path keeps out what the user had staged). Otherwise commit nothing (no file is committed unscanned): after a landing or a park, **Stop the run** with `<reason>` `run log failed`; at a stop or the end, say it in the closing message.

`land.py` lands, and nothing else does. It moves a branch only after its own checks: secrets, and on the way to `<target>` every change of a protected file. Run each call alone, from `<root>`, with `<target>`, `<item>` and `<task>` from the run prompt and your own dispatches:

```
python3 -I <skill>/land.py task <run-folder> <item> <task>
python3 -I <skill>/land.py prepare <run-folder> <item> --target <target>
python3 -I <skill>/land.py finish <run-folder> <item> <item hash> <target hash> --target <target>
python3 -I <skill>/land.py run <run-folder> --target <target>
```

**A task branch** lands on the item branch as soon as `ordo:code-reviewer` has APPROVED it: `land.py task`. Work built on the item branch itself needs no such call.

**Land an item** when every task has `ordo:code-reviewer` APPROVED and is on the item branch, and the item has `ordo:qa` PASS and `ordo:po` ACCEPTED, counting only the steps that are on. One item lands at a time: finish one item's landing (landed or parked) before the next starts; the other items keep building meanwhile, and no other helper works on the landing item's branch.
1. **Landed already?** `git log --merges --first-parent --format='%H %P %s' projectrun/<name>..<target>` lists this run's landings: the merge hash, its two parents, the subject. For a line with `Merge branch 'projectrun/<name>-<item>'`, run `git rev-parse projectrun/<name>-<item>`. Only when it prints that line's third hash (the second parent) did the item land before a stop or a compaction: go on at step 6 with the line's first hash. Otherwise go on at step 2.
2. **Task branches again.** `land.py task` for every task branch of the item that `git branch --list "projectrun/<name>-<item>-t*"` shows (the item branch's name plus `-t<number>`), landed before or not. `up to date:` is the answer for one that had landed. `merged:` here means `ordo:qa` and `ordo:po` did not see that task: when all are merged, run the two again on the item branch (the steps that are on), and on PASS and ACCEPTED start again at step 1, where the call now prints `up to date:`. Then `git diff --no-renames --name-only <target>...<item branch>`: when it prints nothing, the item holds no change, and `land.py` could still print `landed:` for it. Park it with `--choice "parked: nothing to land, the item branch holds no change"`, never set it to `done`.
3. **Target into the item.** `land.py prepare`. It prints `prepared: <item branch> <item hash> target <target hash>`, also when there was nothing to merge. Keep both hashes.
4. **Full suite** by a suite runner on the item branch: every suite command of the run prompt. Its brief gives the item hash and says: right after the first command run `git rev-parse HEAD`; when it is not that hash, run nothing and report it (then treat it as `moved:` below). Any non-zero exit is red: park the item with `--choice "parked: full suite red after merging <target>"` and, on stdin, the command and its failing lines, and land nothing of it. Never fix it within the run: the fix waits for the user.
5. **Item into the target**, only on green: `land.py finish` with the two hashes of step 3. `landed: <target> <merge hash>`: go on. `up to date: ...`: nothing landed: park the item the same way (step 2).
6. **Commit hashes.** `git log --format='%H %(trailers:key=Decision,valueonly,separator= )' <merge hash>^1..<merge hash>` lists every commit that just landed with the decision IDs of its trailers. For each ID on each line, `python3 -I <skill>/decision_log.py add-commit <run-folder> D-<n> <hash>`. A non-zero exit stops the run (**Stop the run**, `run log failed`), as for `append`.
7. **Done.** `python3 -I <skill>/run_index.py set <run-folder> <item> done`.

The hashes of step 3, the suite result, or the `ordo:qa` or `ordo:po` verdict on the item branch as it stands no longer at hand (a compaction): get the missing verdict first, then start the landing again at step 1, suite included.

**What `land.py` prints.** Exit 0: `merged:` (task), `prepared:`, `landed:`, or `up to date:` (nothing to merge; for a task branch that had not landed before, its dev is a helper without its result, `## Helpers`). Exit 1: a check said no and nothing moved:

| Line | What follows |
|---|---|
| `conflict: <path>, ...` | Brief the item's dev: on the task branch (`task`) `git merge --no-ff <item branch>`, on the item branch (`prepare`) `git merge --no-ff <target>`; resolve, rerun the item's tests, scan, `git commit --no-edit`, and report whether the resolution changed logic or only kept both sides' lines. Changed logic goes to `ordo:code-reviewer` first; a business choice parks the item. Then the same call again; a second `conflict:` in it parks the item. |
| `protected: <path>, ...` | Park the item, the reason naming each file. Never take the change out yourself or have it taken out. |
| `secret: ...`, `not scanned: ...` | Park the item, the reason naming the path, the line and the class it printed, never the matched text. |
| `checked out: <branch> in <folder>` | A helper still holds the branch: wait for its result when it still runs, then the detach message (`## Helpers`) and the same call once more. Still held, no helper's folder, or the line comes again: park the item. |
| `moved: ...`, `not prepared: ...` | Something changed the branch since the hashes were read. `task`: the same call once more. Else start again at step 1, suite included. A second time in one landing: park the item. |
| `target changed: ...` | The project plan names another target than the launch did. **Stop the run** with `<reason>` `target branch changed`. So too when the guard denies a `land.py` call that is exactly one of the forms above, with the run prompt's target: it reads the same plan line. |

Exit 2 (`land: ...` on stderr) moved nothing either. A name or hash you mistyped: correct it, once. Anything else: park the item with that line as the reason. A path that holds a backtick, `$`, `"` or `\` stands in the excerpt only, and the choice says so.

After each landing or park, reconcile the blocks and close the audit for the item (`## Audit log`), then commit the run records, `<what>` being `<item> landed` or `<item> parked`.

## Usage guard, notifications and restart

**Usage guard.** The run prompt names the 7-day usage percentage `<p>` at which the run stops (`Stop at <p>% 7-day usage`). Before the run's first item step, and each time a step finishes (a helper returns, or a command of an item ends), read the 7-day figure before you start anything else, with exactly this command (its allow rule names it whole):

`env -u ORDO_USAGE_NOW python3 -I <skill>/usage_capture.py read`

It prints the percentage and exits 0 only for a fresh reading (under 30 minutes old). Go on only when it exits 0 and the figure is below `<p>`, and then reconcile the blocks (`## Audit log`) before the next step. A figure at or above `<p>` (equal stops too), or a non-zero exit (no reading, a stale, unreadable or malformed file), stops the run: **Stop the run** below. The 5-hour figure has no effect on the run. When the run prompt says `Usage guard: off` (the launch override), never read the figure and never stop for it.

**Stop the run**, in this order:
1. **Nothing new.** Start no new helper, command or step for any item. Wait for the helpers still running and do not act on what they return; their work stays on its branches for a restart.
2. **Log it.** `python3 -I <skill>/decision_log.py append <run-folder> --item run --task usage-guard --plan-line "<project plan>: Stop at <p>% 7-day usage" --choice "stopped: <reason>" --asked "whether to go on past the launch-set 7-day usage limit" --excerpt -`, with the read's output (its figure or its note) on stdin. `<reason>` is `7-day usage <n>% at or above <p>%`, `no fresh 7-day reading`, `run log failed`, `audit chain broken`, `sandbox not in effect` or `target branch changed` (for a reason other than usage, `--task`, `--plan-line` and `--asked` name that check and what it printed goes on stdin). Keep the printed `Decision: D-<n>`.
3. **Save the state.** For every item `python3 -I <skill>/run_index.py read <run-folder>` lists as `running`: `python3 -I <skill>/run_index.py set <run-folder> <item> waiting`. A restart resumes `waiting` items; the others keep their status, and no item is parked for the stop. Then reconcile the blocks and close the audit with `run` (`## Audit log`); here a `limit:` line parks nothing, and a failure is noted for the report.
4. **What is left in the project.** `python3 -I <skill>/sandbox.py appeared <root>`, then `git worktree list`: both go into the report (`## End of the run`, step 5), and neither stops anything.
5. **Final report.** Write `<run-folder>/report.md` with `python3 -I <skill>/run_files.py write <run-folder> report.md`, the text on stdin as a here-document: the line `Stopped: <reason> (D-<n>).` (without the ID when step 2 failed); each item with its status after step 3 (`done`; `parked` with its reason and log ID from `parked.md`; `waiting`: not finished, resumes on a restart); the `## Blocked calls and audit chain`, `## Left in the project` and `## What the run's protection does and does not stop` sections as at the end (`## End of the run`, step 5); the 7-day figure at the stop, or "no reading"; the line `The run's allow rules and sandbox settings leave as its last step; any left over, the next start removes.`; and the line `Restart: ask for /ordo:projectrun in <root> again and start the run; done items are skipped, parked items stay parked.`
6. **Commit**, but not at a stop for `sandbox not in effect`: there git could run a project hook unprotected, so the closing message says the records are uncommitted. The recipe of `## Landing`, `<what>` being `stopped`.
7. **Notify:** the stop notification (below).
8. **Remove the rules**, as the run's last call: `python3 -I <skill>/allow_rules.py remove <root>`, exactly that text alone in its call, `<root>` as the run prompt names it, no redirect (it runs outside the sandbox, which knows that text only). No call is possible after it: end with a short closing message that asks the user nothing. When the removal exits non-zero or is denied, the message says so: the rules and the sandbox settings file stay until the next start's step 1 removes them.

A non-zero exit in steps 2 to 6: note it in the report when it can still be written, and go on with the next step; a stop always ends with steps 7 and 8. A run that ends because `decision_log.py` or `run_index.py` cannot write (`## Parking instead of waiting`) stops the same way, with `<reason>` `run log failed` and the steps that can still run.

**Notifications.** One PushNotification at each of these three moments, and at no other. Its text holds only the run's name (`<YYYY-MM-DD>-<slug>`), item names and statuses, in exactly these forms (a list is the item names, comma-separated, or `none`):
- **Park**, right after step 2 of Park the item: `ordo run <name>: <item> parked.`; for a park at the blocked-call limit (`## Audit log`), `ordo run <name>: <item> parked, blocked calls, rule <rule>.` with the rule of its `limit:` line.
- **Stop**, at step 7 above: `ordo run <name> stopped: <7-day usage limit | no 7-day reading | run log failed | audit chain broken | audit log failed | sandbox not in effect | target branch changed>. Done: <items>. Parked: <items>. Not finished: <items>.` For an audit denial (`## Audit log`) this is the only call left; send it with the statuses as you last read them.
- **Finish**, when the run ends with every item done, parked or held back, at step 8 of `## End of the run`, before the rules are removed: `ordo run <name> finished. Suite: <green | red | red, no result>. Done: <items>. Parked: <items>. Not started: <items>.`, followed by ` Run branch not merged.` when step 7 there merged nothing, and by ` Audit chain broken.` when the end's `audit.py copy` found the chain broken.

Nothing else from the run goes into a notification: no reason, quote, finding, question, test output, code, command, file path, log ID or secret. The user reads those in the log and the report.

**Starting again.** The user may start a stopped run again (Start in `SKILL.md`, Starting again): the same run folder, a fresh launch summary and a new launch yes. The run session then starts from the run index as it stands (`## First steps`). A `done` item gets no step (it has landed). A `parked` item stays parked for this run too, and the items that depend on it stay held back. A `waiting` item runs (a `running` one, left by a crashed session, counts as `waiting`), but first look whether it has landed already (`## Landing`, step 1; when it has, steps 6 and 7 close it, and nothing else runs) and whether its branch is held (`## Helpers`, When a dev has ended); one with branches from an earlier launch goes on from them as they stand, and work a helper finished after a stop is reviewed, as the normal flow would, before anything builds on it.

## End of the run

The run ends when every item is `done` or `parked`, or `waiting` but held back by a parked item (`## Parking instead of waiting`, step 5), and no helper of the run is running. The usage read after the last step comes first and can still stop the run; once step 1 below starts, the end runs to its last step.

1. **Last full suite** on `<target>`, by a suite runner (`## Helpers`) whose first command is `git switch --detach <target>`: every suite command of the run prompt. Note for each command its exit code and the summary line it prints (its counts). Any non-zero exit makes the suite red, and so does a command that did not run (denied, or stopped by the sandbox): its report line says `red (did not run)`. A suite runner that ends without its result twice (`## Helpers`): the report and the notification say `red, no result`. A red suite undoes no merge and parks no item; fix nothing here.
2. **Run-level acceptance**. When `ordo po_acceptance_tier2` is off (switch rule, `ordo:workflow`): no dispatch, the verdict is `off`. Otherwise one `ordo:po` dispatch, its first command `git switch --detach <target>`. Wait for its result. Its brief starts with the group goal (`ordo:goal`), says `Run-level acceptance inside a project run.`, and carries: the project spec path, the project plan path, the full paths of `index.md`, `parked.md` and `decisions.md` in `<run-folder>` (on the run branch, so not in the po's worktree: it reads them there), each item with its status and its spec, the items landed on `<target>`, and the suite result of step 1; it asks the po to edit nothing. Keep its whole report.
   - `ACCEPTED`: go on.
   - `ESCALATE`, `REJECTED`, or no verdict (twice no report, `## Helpers`, or `none — no spec`): no fix round, no answer. Log it: `python3 -I <skill>/decision_log.py append <run-folder> --item run --task acceptance --plan-line "<project plan>: run-level acceptance" --choice "group goal left open: run-level po <ESCALATE | REJECTED | no verdict>" --asked "<the po's Escalations, or the fix of its unmet criteria, in plain words>" --excerpt -`, with the po's report quoted word for word on stdin. Keep the printed `Decision: D-<n>`.
3. **Transcripts**. Archive the run session's own transcript and those of the helpers it dispatched: `python3 -I <skill>/transcript_archive.py archive <run-folder> run <transcript> [<helper transcript> ...]`. The session's transcript is `<home>/.claude/projects/<dir>/<id>.jsonl`: `<home>` is the home folder, `<dir>` is `<root>` with every character that is not a letter or a digit replaced by `-`, and `<id>` is this session's ID: `python3 -I <skill>/audit.py session <run-folder>` prints it. A helper's is `<home>/.claude/projects/<dir>/<id>/subagents/agent-<agent id>.jsonl`, with the agent ID its result named. Write each path out in full, with no `~`, variable or glob. A refusal or a non-zero exit: note the helper's line for the report and go on. Then reconcile the blocks and close the audit with `run` (`## Audit log`): a `limit:` line parks nothing here; keep the `blocks` output and the `copy` result for the report; a broken chain does not stop the end.
4. **ROADMAP.** `python3 -I <skill>/run_files.py roadmap-final <run-folder>` appends to each line under `Items:` in `## Current goal` of `<root>/ROADMAP.md` (on the run branch) its final status: ` (final: done)`, ` (final: parked, D-<n>)` or ` (final: not started)`, from the run index and `parked.md`. It changes nothing else, and the run never removes or closes the goal: only the user does, after reading the report.
5. **Final report**. First `python3 -I <skill>/sandbox.py appeared <root>`: `appeared: <path>` is a protected file that was not there at the launch (leave it in place), `appeared: none` says there is none, and `cannot tell: <why>` (exit 1) goes into the report as it stands and stops nothing. Then `git worktree list`: every line under `<root>/.claude/worktrees/` is a helper's worktree Claude Code left behind. Read the 7-day figure once more with the usage guard's command (a non-zero exit is `no reading`; it stops nothing here). Then write `<run-folder>/report.md` with `python3 -I <skill>/run_files.py write <run-folder> report.md`, the text on stdin as a here-document, in this form and order:

   ```
   # Project run <name>: final report

   Finished: <YYYY-MM-DD>. Target branch: <target>. Run branch: projectrun/<name>.

   ## Items
   - <item>: merged into <target>
   - <item>: parked, <the reason from parked.md> (D-<n>)
   - <item>: not started, held back by <the parked item it depends on>

   ## Blocked calls and audit chain
   Audit chain: <intact, <n> lines, last <sha256> | broken: <the copy's broken: line>> (copied to transcripts/audit/, fingerprint in fingerprints.sha256, redacted view audit-view.txt).
   - <item>: <k> blocked calls
     - audit line <n>, D-<m>: <tool> <denied | not completed>, rule <rule>
   - no item: <k> blocked calls
     - audit line <n>, D-<m>: <tool> <denied | not completed>, rule <rule>
   <or, with no block: "No blocked calls.">

   ## Suite on <target>
   - `<command>`: <green | red> (exit <n>), <its summary line> | no result
   Suite: <green | red | red, no result>

   ## Run-level acceptance
   Verdict: <ACCEPTED | ESCALATE | REJECTED | no verdict (D-<n>) | off (po_acceptance_tier2 off)>
   <the po's Criteria and Escalations sections, copied word for word; none when off>

   ## Group goal
   <one line: "Open: the run-level po accepted; it closes when you confirm, or you cancel it." | "Open: run-level acceptance is off; it closes when you confirm its acceptance criteria are met, or you cancel it." | "Open: the run-level po returned <verdict> (D-<n>); it stays open until you have answered the escalations or decided the fix, or you cancel it.">

   ## Left in the project
   - Protected files that were not there at the launch: <each path; left in place, look at them before you use the project | none | cannot tell: <why>>
   - Helper worktrees left behind: <n> in .claude/worktrees (`git worktree list` names them; one may hold work that was never committed, so look first with `git -C <path> status`, then `git worktree remove <path>`, with `-f -f` when it is locked or holds files you do not need) | none

   ## What the run's protection does and does not stop
   Every command of the run and every program it started ran in Claude Code's sandbox. It stops a script from changing anything outside the project (temporary folders apart), from changing the project's protected files that were there at the launch (settings, git's config and hooks, project skills, agents and hooks, ordo add-ons, .mcp.json, every CLAUDE.md), and from reaching a website or local service the launch summary did not list. An item that changes a protected file is not landed by the run's landing script. Two things ran outside the sandbox: the removal of the run's rules, and evals from plans you approved (<none ran | the items whose evals ran>); eval cases are unprotected and can do anything you can.
   It is not a guarantee: Claude Code's docs say the sandbox is not a security boundary and recommend a container or virtual machine for one. It does not stop these: Edit and Write calls run outside it: the guard hook stops edits of protected files, the run's allow rules keep the others inside the project, and a general Edit or Write permission of your own opens the rest; hooks and MCP servers are not covered; a script can read files, some credentials included (for example the gh token); a script can change any other file in the project, git branches and history included, and one that commits straight to the target branch bypasses the landing check; a new protected file can appear in a folder the sandbox does not list; with local access on, every service on this computer is reachable; a named local port works only for programs that use the sandbox's proxy; your own sandbox exceptions and permission settings widen it.
   The allow rules and the guard hook catch an agent's typed mistakes. The audit log shows afterwards what was called: a hook wrote each tool call of the run and its helpers, hash-chained, outside the project, but not what the called program did. The chain shows a change to the lines up to the last copy (their hashes are committed); lines after it, or a hook that stopped writing, can go unseen.

   ## Transcripts
   <archived: <n> files, fingerprints in fingerprints.sha256 | not archived: <the helper's line>>

   ## Allow rules
   The run's allow rules and sandbox settings leave as its last step; any left over, the next start removes.

   ## 7-day usage at the end
   <n>% | no reading
   ```

   After a stop for `sandbox not in effect` the protection section starts instead with: `The sandbox was not in effect in this session (<the line verify printed>), so no item step and no project script ran.` A step that failed (a non-zero exit in steps 1 to 4) gets one line in the section it belongs to, naming the step and its exit code, with no quoted output. `## Blocked calls and audit chain` takes the chain status from step 3's `copy` (its `ok:` or `broken:` line) and every `block:` of step 3's `blocks`, grouped by item in its `count:` order, each with its audit line and the log ID its decision log entry got; never a command or an input line.
6. **Commit the run records** (`## Landing`), `<what>` being `finished`, with `ROADMAP.md` added to the `git status`, `git add` and `git commit` calls. When nothing could be committed, skip step 7.
7. **Run branch into the target.** First `git diff --no-renames --name-only <target>...projectrun/<name>`: it may list only files under `docs/projectruns/<name>/` and `ROADMAP.md`. Any other path: do not land it. Else `python3 -I <skill>/land.py run <run-folder> --target <target>`: `landed:` or `up to date:` is merged. Any other line, a denied call or exit 2: it stays unmerged, with no second try and no helper; its records are on it. Unmerged: write the report again as in step 5 with the line `Run branch not merged: <other files on it: <paths> | the line land.py printed | the call was denied>` under its `Finished:` line, commit it as in step 6, `<what>` being `run branch not merged`, and say it in the finish notification and the closing message.
8. **Notify:** the finish notification (`## Usage guard, notifications and restart`, Notifications), with the suite's status from step 1.
9. **Remove the rules**, as the run's last call, exactly as at a stop (**Stop the run**, step 8). The closing message gives the report's path, the suite result, the run-level verdict, the state of the group goal as the report's `## Group goal` line says it, and whether the run branch was merged into `<target>`.

A non-zero exit in steps 1 to 7 not handled above: note it in the report when it can still be written (or in the closing message), and go on with the next step; the end always finishes with steps 8 and 9. A non-zero exit of `decision_log.py` here does not stop the end: it is noted, and the report names the verdict without a log ID.
