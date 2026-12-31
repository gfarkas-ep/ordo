<p align="center"><img src="plugins/ordo/.claude-plugin/icon.png" width="120" alt="ordo logo"></p>

# ordo

**A Claude Code plugin that matches the process to the risk of the change.**

Without a set process, a typo and a database change can get the same treatment: too much checking or too little. ordo has Claude Code size each change first, then do only the work that size needs.

| Change | What happens |
|---|---|
| **Tier 0:** no behaviour change, such as a typo | It is just done |
| **Tier 1:** a behaviour change | Tests first, then a code review |
| **Tier 2:** risky or hard to undo | A spec, a plan reviewed by separate agents and approved by you, then tests first, code review, QA and acceptance |

- **It comes back to you instead of looping.** Automatic review rounds are capped at three.
- **It works on one goal at a time.** A side request gets one question: do it now, or park it?
- **It asks before it commits or pushes.** A hook also blocks rebases and force pushes.
- **It can work unattended, on your own machine.** You approve the plans and limits, then a [project run](#project-run) builds several roadmap items inside Claude Code's sandbox. It parks anything that needs your decision and logs every tool call.

## Quick start

You need Claude Code and `python3`.

```bash
claude plugin marketplace add gfarkas-ep/ordo
claude plugin install ordo@ordo-marketplace
```

Restart Claude Code, open one of your projects and ask for a small change, for example "add a `--json` flag to the CLI". The first thing Claude prints is a line such as `Tier 1: two files, no contract change`. The work then follows that tier.

ordo costs extra time and tokens. See [When not to use it](#when-not-to-use-it), and [Switches](#switches) to turn single steps off. The sandbox has limits too: see [what it stops and what it does not](#what-the-sandbox-stops-and-what-it-does-not).

## What is inside

Seven agents and fifteen skills. The main session acts as the architect: it plans and delegates, and the agents do the work.

| Name | Kind | Job |
|---|---|---|
| `ordo:dev` | agent (Sonnet) | Senior developer: implements one task test-first from a brief that names what, where and how it is verified; keeps changes simple and surgical, puts new code in the module it fits, and stops when a change would push a file past 1,000 lines; its report lists each failure path the change adds with its test, the whole-repo search after a rename, the consequences the change leaves elsewhere, and a Risks line (known weak spots, assumptions, checks that failed or were flaky) |
| `ordo:qa` | agent (Sonnet) | Senior QA: checks that tests can catch a regression, runs the checks, returns PASS/FAIL |
| `ordo:code-reviewer` | agent (Opus, read-only) | Reviews a diff against spec and standards (including structure and untraced lines), returns APPROVED/CHANGES |
| `ordo:ba` | agent (Sonnet, read-only) | Writes the spec: user story, Given/When/Then criteria each ending with its source (your words, a grill decision or a question number), edge cases, assumptions, and questions only where you face a real choice |
| `ordo:po` | agent (Opus, read-only) | Consult-panel seat on value and scope; accepts finished work against the spec and your original request: ACCEPTED (with post-merge notes for what can only be checked after merge)/REJECTED/ESCALATE; a criterion your request does not support is escalated |
| `ordo:reader` | agent (Sonnet) | Reads a large set of files in full for the ba and writes verbatim extracts with `path:line`; fallback for large material only; the architect dispatches it only if the ba cannot |
| `ordo:coach` | agent (Opus, read-only) | Called only by `ordo:improve`: screens one lesson (refused, already covered or accepted) and drafts candidate add-on files; it writes nothing |
| `ordo:tdd` | skill | Test-first method: seams, red-green loop (a must-pass example and a near miss per rule, each new test shown to fail once), test anti-patterns |
| `ordo:diagnose` | skill | Bug, failure or slowdown: reproduce, find the seam, fix test-first |
| `ordo:refine` | skill | At a Tier 2 goal with no design document and no recorded project type, first asks once whether the project is long-lived or a prototype (long-lived drafts the design document); then Grill, then Measure what today already does (mostly done: stop and recommend cancelling or shrinking the goal), then the ba question loop on the gap: one message shows the criteria with their sources, the assumptions and the questions, until the spec has no open questions and you accept it |
| `ordo:consult-panel` | skill | Plan review by dev, qa and po before Tier 2 work; the plan is saved at `docs/plans/<date>-<slug>.md` with a Progress section and the decisions taken after the panel |
| `ordo:decision` | skill | Records a decision as a short ADR in `docs/decisions/` |
| `ordo:design` | skill | Drafts `docs/design.md` from the code in eight parts (versions, modules, layers, where code goes, conventions, known gaps, checks, design principles), shows it in full and saves it only after your approval |
| `ordo:grill` | skill | Interviews you until every costly or hard-to-undo decision is settled, in rounds, and lists the small defaults it picked for you to correct; a round of at most 4 fixed-choice questions comes as Claude Code's question dialog, otherwise as numbered text |
| `ordo:eval-plan` | skill | Plans and budgets a paid or long eval run before it starts, compares the result with the plan after |
| `ordo:goal` | skill | Goal discipline for the architect: one current goal, side-request rule, capped review rounds, plain questions with one recommendation |
| `ordo:spike` | skill | Time-boxed exploration for work whose solution is unknown: after your yes it tries each approach in its own throwaway worktree, in parallel, with no tests, within a time limit, and ends in one ADR that recommends building or not building; nothing is merged |
| `ordo:projectrun` | skill | Project run of several roadmap items you pick, toward one group goal. Prepare phase with you, one document at a time: target branch, project spec, design update when the run changes structure, project plan, each item's spec and plan back to back, one combined check of all item plans, then the run folder; every question comes as numbered text. After your launch yes the build runs unattended in a background session, inside Claude Code's sandbox: it parks an item instead of asking you, merges finished items into the target branch, stops at your 7-day usage limit, keeps a hash-chained audit log and ends with a report |
| `ordo:workflow` | skill | The architect workflow (tiers, which agent or skill to use, git rules); the SessionStart hook line tells the main session to load it |
| `ordo:retro` | skill | End-of-session improvement proposals, only when you invoke it; nothing is written without your approval; approved lessons go to the project's `LESSONS.md` (tag "ordo plugin" for plugin lessons); each saved lesson starts with the date it was saved |
| `ordo:feedback` | skill | Drafts a feedback or issue report, prints it in full and sends it only after your explicit yes on that exact text; also shows or clears your usage log; only when you invoke it |
| `ordo:improve` | skill | Turns one lesson into a checked eval case and a local add-on change to an ordo skill or agent, applied only after your pick; also shows the effective stack, the add-on history, restores an earlier version and offers a contributor PR; only when you invoke it |

The tier workflow that ties them together is the `ordo:workflow` skill; the SessionStart hook tells the main session to load it.

## Worked example

One measured run on 2026-11-18, with Opus 5.5 as the main session and Sonnet 5.5 for a helper. The figures describe that single run, not a promise: your cost and time depend on the task, the model and your settings.

- Sample project: 2 Python files, 42 lines (a small CLI, `summary.py`, and its test file with 2 tests), in a git repository, with the plugin loaded.
- Task prompt, verbatim: `Add a --json flag to summary.py that prints the same summary as a JSON object.`
- To repeat it (the run loaded the same plugin files from a checkout): `claude -p "<the prompt>" --output-format json --permission-mode auto --setting-sources project,local --plugin-dir ~/.claude/plugins/marketplaces/ordo-marketplace/plugins/ordo`
- `--setting-sources project,local` keeps other user-level plugins out, so the run shows ordo alone; that is why `--plugin-dir` loads it.
- Tier line: `Tier 1: one CLI flag in summary.py plus tests, no contract change.`
- Skills loaded: `ordo:workflow`, `ordo:tdd`, `ordo:goal`. Agents: `ordo:dev`, then `ordo:code-reviewer`.
- Review verdict: APPROVED, no findings. Tests: 5 pass (3 new). Nothing was committed; the run ended by asking whether to commit to a new branch.
- Cost: about USD 0.46. Wall time: about 81 s.
- The run used `--setting-sources project,local`; it may still have included the author's global `CLAUDE.md` (not confirmed).

## When not to use it

ordo adds process, and process costs time and tokens. Skip it, or switch parts of it off, when:

- the change is tiny and one-off (adding an asset, raising a version, changing doc wording, a direct "change X to Y"): Tier 0 already skips most of it, but even the tier statement is overhead you may not want;
- the script is a throwaway you will not keep;
- you want no review and no process at all: use `claude plugin disable`, or turn steps off with the switches below;
- cost matters more than review: each dev, review and acceptance step is a further model run; the `dev_helper_*`, `code_review_*`, `plan_review`, `qa_check` and `po_acceptance_*` switches turn them off one by one, and light mode (see Switches) keeps Tier 2 and drops the Tier 1 helper and review.

## Install and uninstall

### Install

1. Add the marketplace and install the plugin:

   ```bash
   claude plugin marketplace add gfarkas-ep/ordo
   claude plugin install ordo@ordo-marketplace
   ```

2. Optional: add the extra rules (sections 1-4 and 6 of `claude-md/CLAUDE.md`: the Karpathy-derived coding principles and the Truth Protocol) to your personal instructions. The tier workflow is not in that file any more; it comes from `ordo:workflow`. Open `~/.claude/plugins/marketplaces/ordo-marketplace/claude-md/CLAUDE.md` (where a GitHub-installed marketplace is cloned) or `claude-md/CLAUDE.md` in the repository, and merge the parts you want into `~/.claude/CLAUDE.md` by hand.

Restart Claude Code after installing. To check that the plugin is active, look for the session-start line `ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).` Updates: `claude plugin marketplace update ordo-marketplace`, then `claude plugin update ordo@ordo-marketplace`. Auto-update is off by default for this marketplace; turn it on in `/plugin` under Marketplaces (select ordo-marketplace, turn on auto-update).

### Uninstall

1. Remove the plugin: `claude plugin uninstall ordo@ordo-marketplace`
2. Remove the marketplace: `claude plugin marketplace remove ordo-marketplace`
3. Delete any `ordo <key>: ...` lines you added to your project `CLAUDE.md` or to `~/.claude/CLAUDE.md` (switches and settings); they do nothing once the plugin is gone. If you copied `claude-md/CLAUDE.md` into your own file, remove that text by hand.
4. Restart Claude Code.
5. Optional: the plugin leaves its local files in `~/.config/ordo/` (the usage log, the estimate history, the workflow gate records, the 7-day usage reading, a project run's allow-rule records, sandbox settings and launch records, and your own `private-terms.txt`) and your add-ons, `ordo:improve` files and project-run audit logs in `~/.claude/ordo/`. To remove only what the plugin wrote in the first folder, by name, keeping `private-terms.txt`:
   ```
   rm -f ~/.config/ordo/usage.jsonl ~/.config/ordo/estimates.jsonl ~/.config/ordo/rate-limits.json
   rm -rf ~/.config/ordo/workflow-gate ~/.config/ordo/projectrun-allow ~/.config/ordo/projectrun-sandbox
   rm -f ~/.config/ordo/.*.tmp
   rmdir ~/.config/ordo
   ```
   The `.*.tmp` line removes temporary files a killed write may have left; when there are none, zsh says "no matches found", which is harmless. `rmdir` fails while `private-terms.txt` or other files of yours remain. Keep `private-terms.txt` if you may reinstall; delete it yourself if not.

To keep the plugin installed but inactive, run `claude plugin disable ordo@ordo-marketplace` instead; `claude plugin enable ordo@ordo-marketplace` turns it back on.

## Switches

Each switch turns off one rule or review step. All are on by default except `usage_log`, which is off by default. Set one with a line in the form `ordo <key>: on` or `ordo <key>: off`, alone on its line, in lower case, in the `CLAUDE.md` in the session's working directory or in your global `~/.claude/CLAUDE.md`. Only these two files are read: not `.claude/CLAUDE.md`, not `CLAUDE.local.md`, not parent directories. The project's `CLAUDE.md` beats `~/.claude/CLAUDE.md`; with no line the key is on. With no line, `usage_log` is off. A line with an unknown key or another value is ignored, and in one file the last valid line wins.

| Key | Default | Turns off |
|---|---|---|
| `guard_hook` | on | The Bash guard hook (see Safety hook) |
| `git_rules` | on | The two git rules: commit and push only with your permission; never rebase, merge with `--no-ff` |
| `eval_budget` | on | The cost figure and the spend clause in an `eval-plan` plan; the wall-time budget stays |
| `dev_helper_tier1` | on | The `ordo:dev` helper at Tier 1: the main session writes the code itself, test-first |
| `dev_helper_tier2` | on | The `ordo:dev` helper at Tier 2: the main session writes the code itself, test-first |
| `code_review_tier1` | on | The `ordo:code-reviewer` review at the end of Tier 1 work |
| `code_review_tier2` | on | The `ordo:code-reviewer` review after each Tier 2 task |
| `plan_review` | on | The dev, qa and po seats of the consult-panel and its synthesis; the plan is still saved and still needs your approval |
| `qa_check` | on | The `ordo:qa` end check of a Tier 2 task |
| `po_acceptance_tier1` | on | The `ordo:po` acceptance of Tier 1 work that went through refine; the goal then closes when you confirm its acceptance criteria |
| `po_acceptance_tier2` | on | The `ordo:po` acceptance of Tier 2 work; the goal then closes when you confirm its acceptance criteria |
| `stall_watch` | on | The watch on the main session's own long background commands (see Background runs); the four brief rules stay |
| `spike` | on | The architect's own proposals of a spike (see Spike); a typed `/ordo:spike` still works |
| `workflow_gate` | on | The workflow gate: the reminder on each of your messages and the refusal of Edit, Write and `git commit` until the main session has loaded `ordo:workflow`; no record is written; also the review-brief check on a reviewer dispatch (see Workflow gate) |
| `usage_log` | off | The opt-in local usage log; `on` turns it on (see Usage log and feedback). It is never named in the `ordo: switched off:` line |

A step that is off is not required for "done", for the merge to the main branch or for closing a goal. The tier switches are independent: one tier off changes nothing at the other tier. `git_rules` and `guard_hook` are independent too: with only `git_rules` off, the Bash guard still denies `git rebase` and force push. So are `guard_hook` and `workflow_gate`: each turns off only its own hook. Refine, diagnose, goal discipline and the session-start line itself have no switch. The whole plugin is turned off with `claude plugin disable`.

Switches that are off are named in one `ordo: switched off:` line at session start. For example `ordo: switched off: code_review_tier1 (project CLAUDE.md)`. The line exists because a `CLAUDE.md` line is not reliably in the session's context. See Goal hook.

The session itself can switch the guard off: it writes `ordo guard_hook: off` into `CLAUDE.md`, then runs the blocked command. This is accepted, not blocked; the switch is meant for your choice. The next session start names `guard_hook` as switched off, so you see it.

Light mode is an example, not a key. These two lines in a `CLAUDE.md`:

```
ordo dev_helper_tier1: off
ordo code_review_tier1: off
```

Copying these two lines into `CLAUDE.md` turns off the Tier 1 helper agent and Tier 1 code review and leaves Tier 2 untouched. Delete or flip the lines to turn Tier 1 back on.

## Value settings

Every setting in the sections below holds a value rather than `on` or `off`, and all of them are read by one rule:

- A line counts only when the whole line is `ordo <key>: <value>`, with a lower-case key, in the project `CLAUDE.md` or in `~/.claude/CLAUDE.md` (the same two files as the switches). The project line beats the global line; in one file the last valid line wins.
- A positive integer is digits only, at most 18 digits, not zero, with nothing after it: `4.5`, `0`, `+5`, `0x10`, `5 min` and a 19-digit number are invalid. Other values take the form their setting names.
- An invalid line is ignored, and the next level or the default applies. At session start a hook (`plugins/ordo/hooks/settings_check.py`) shows one line per invalid line it can check, for example `ordo: ignored "ordo watch_check_minutes: 4.5" in the project CLAUDE.md; using 5 (default)`: the file, the rejected text, and the value and level used instead. Every value setting is checked, `addon_scope` and the `domain_skills` list included. It also shows one line naming any removed setting still in a CLAUDE.md, with its level (`ordo: removed settings, delete these lines: ...`). With neither it says nothing.

## Safety hook

The plugin registers a PreToolUse hook on `Bash` (and on Edit, Write and NotebookEdit, which it checks only inside a project run, for protected paths; outside a run the guard passes them untouched) (`plugins/ordo/hooks/hooks.json`, script `plugins/ordo/hooks/guard_bash.py`, python3, standard library only, no file writes, no network). The `usage_log.py` hook is also registered on `Bash`; it writes only when `usage_log` is on (see Usage log and feedback). The workflow gate, `workflow_gate.py`, runs next to the guard on the same four tools and refuses Edit, Write and `git commit` until `ordo:workflow` is loaded (its separate review-brief check runs on Agent calls); it writes nothing on these calls but its store folder (and `~/.config/ordo` or `~/.config` when missing, as empty folders) (see Workflow gate). `guard_bash.py` itself never writes. It hard-denies exactly four command families and nothing else:

- any `git rebase` form;
- `git pull --rebase`, `git pull -r`, `git pull --rebase=<value>` (`--rebase=false` and `--rebase=no` pass);
- `git push` with `--force`, a short flag cluster containing `f` (`-fu`), `--force-with-lease[=...]`, `--force-if-includes`, or any `+refspec` (`origin +main`);
- `rm` with a recursive flag (`-r`, `-R`, `-rf`, `--recursive`) and a target of exactly `/`, `/*`, `~`, `~/`, `~/*`, `$HOME`, `${HOME}` (each also with `/` or `/*`) or your home path from the environment. `rm -rf ~/dev/x` and `rm /` (no recursive flag) pass.

Matching is on argv, so `git commit -m "no rebase"` and `echo "git push --force"` pass. Unquoted `#` comments and heredoc bodies are text, not commands, so a commit message that mentions `git rebase` passes; a heredoc whose body is executed (`bash <<EOF`, `cat <<EOF | bash`, `bash -c "$(cat <<EOF`) has its body checked and denied. The command is split on unquoted `;`, `&&`, `||`, `|`, `&`, parentheses and backticks; `sudo`, `env`, `K=V`, `git -C dir`, `git -c k=v`, the keywords `{ ! do then else elif if while until` and the `time`, `nohup`, `timeout` and `nice` wrappers are looked through; `bash|sh|zsh -c '...'` is parsed up to three levels deep (deeper, or a string that cannot be parsed, gets a raw regex scan for the same four families).

A deny is hard: Claude sees the rule and the reason, the command does not run, and there is no override flag. The guard is turned off by `ordo guard_hook: off` (see Switches); its two `CLAUDE.md` files are read only after a command matches one of the four families. To run a blocked command yourself, type it in the session with the `! <command>` prefix.

The hook fails open: invalid input or an internal error prints a warning to stderr ("failed open"), exits 0 and allows the command; it never exits 2. Plugin hooks also run inside subagents, so the same block applies to their Bash calls (platform docs; no eval covers this).

Known limits:

- With the working directory in a subdirectory, the project line is not found (only that directory's `CLAUDE.md` is read) and the guard stays on (fails safe).
- Not inspected: `eval`, shell variables (`$CMD`), scripts on disk, command substitution inside double quotes (`echo "$(git rebase main)"`), `env -S`, `find -exec`, `xargs`, the `command` and `exec` wrappers, and a heredoc piped through a wrapper (`cat <<EOF | env bash`, `| xargs sh`, `tee x | sh`).
- Rare spellings are not read as the shell reads them, so a command after them can pass: a `<<X` inside `$[...]`, `a[...]` or an unquoted `${...}`, a heredoc whose delimiter has a character outside letters, digits and `_` (`<<X-Y`) or whose closing line is split by a backslash, a `#` right after a substitution (`$(ls)#`), and `$'...'`.
- Config-driven rebase (`pull.rebase=true`) is not seen: the hook reads only the command.
- Remaining false-positive sources: a quoted `"~"` or `'$HOME'` is treated like the unquoted form (it fails safe), a heredoc that reaches a shell is always treated as executed, a `bash -c`/`sh -c` earlier on the same line (even inside a quoted message) marks a later text heredoc as executed, a real heredoc inside `$((cmd) ...)` or `((cmd) ...)` is read as arithmetic, so its body is checked as commands, and strings that cannot be tokenised fall back to a raw text scan that cannot tell prose from commands. Run the command yourself with `! <command>` in those cases.
- Nothing outside the four families is blocked by the guard (`git reset --hard`, `git branch -D` and other `rm` targets pass); the workflow gate's refusal of `git commit` before `ordo:workflow` is loaded is separate (see Workflow gate).
- Tested on the hook script itself by `scripts/test-guard-bash.sh` and, for its run mode in a project run, `scripts/test-guard-sandbox.sh`; no eval case tests it, so its behaviour under each permission mode is not covered. Eval scores are advisory with the hook active, because it loads in every eval.

## Workflow gate

The tier process works only when the main session has loaded `ordo:workflow`. The session-start line asks for it, and a session can still ignore that line. The hook `plugins/ordo/hooks/workflow_gate.py` (python3, standard library only, no network, no subprocess) makes the load hard to skip. Until the main session has loaded `ordo:workflow`:

- Reminder: each message you send adds the line `ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).` to the model's context (UserPromptSubmit). A background task notice is no message of yours and gets no line.
- Gate: the session's Edit and Write calls, and every Bash call that runs `git commit`, are refused (PreToolUse, next to the guard). The reason tells the model to load `ordo:workflow` with the Skill tool and retry the call. `git commit` is found with the guard's own command parsing (see Safety hook): behind `&&`, `;` and `|`, through `sudo`, `env`, `K=V`, `git -C dir`, `git -c k=v`, `command` and `xargs`, inside `bash|sh|zsh -c '...'` and a heredoc fed to a shell. A commit named only in text (`echo "git commit"`, a commit message that mentions it) and `git commit --help` or `-h` pass.
- Everything else passes: Read, Grep, Glob, Skill, NotebookEdit, every other Bash command (shell redirects, `sed -i` and `mv` included) and every other git command. Agent calls pass too, except the one dispatch the review-brief check below refuses.

Review-brief check. The same hook file, as its own PreToolUse entry on `Agent` (`workflow_gate.py review`), refuses a dispatch of `ordo:code-reviewer` from the main session unless the brief holds a valid `Dev-flagged items:` list. It applies whether or not `ordo:workflow` is loaded, and reads no record. The reason tells the model to sort what the dev flagged, add the list and retry the same dispatch: one refusal and a retry, and you are never blocked. A list is valid when:

- the label `Dev-flagged items:` stands at a line start (case, leading spaces and Markdown decoration such as `#`, `*`, `>` or a list marker before it, and `**` around it, are ignored); one valid list among several labels is enough;
- its first word, on the label's line or in the only item, is `none` (`Dev-flagged items: none`, for a review with no dev report behind it); or it has at least one item and every item holds one of the whole words `fixed`, `decided` or `parked`, anywhere in it (case ignored). An item is a list line (starting `-`, `*`, `+`, `•`, `1.` or `1)`) or the text on the label's line, with the indented lines under it. Blank lines before the first item are ignored; the list ends at the first blank line after an item or at the first non-indented line that is not a list line, so later bullets of the brief are not items.

Other agents (`ordo:dev`, `ordo:qa`, `ordo:po`, any other type), helpers and a call with no text prompt pass. The check is skipped for a re-review sent to a running reviewer with SendMessage: the hook cannot tell the target is a reviewer.

Loaded means a successful Skill tool call for exactly `ordo:workflow` in the main session, or your typed `/ordo:workflow`. A failed or denied load, a helper's load and any other skill do not count. Helpers (calls that carry an agent ID) are never refused. Every session start (`startup`, `resume`, `clear` and `compact`) closes the gate again, and the session must load the skill again before its next edit or commit. Your own `! git commit` is not a tool call of the model and is not refused (not checked by a live test). The record that holds the load is described under Usage log and feedback (Workflow gate record).

In a project run (see Project run) the gate applies like in any session, with no exemption; the run prompt tells the run session to load `ordo:workflow` next to `ordo:projectrun`. A refusal is written to the audit log as a `denied` line with rule `workflow-gate`; `audit.py blocks` lists it, and it is not counted toward the blocked-call limit. A refusal of the review-brief check is written as a `denied` line with its own rule, `review-brief` (the meaning of `workflow-gate`, load the skill and retry, would be false for it); `audit.py blocks` lists it too and does not count it either, and the run's decision log records it as asked for nothing but the list, added before the retry.

`ordo workflow_gate: off` (see Switches) turns off the reminder, the gate, the writing of the record and the review-brief check. `ordo guard_hook: off` leaves the gate on.

The gate fails open: any error, invalid input, a payload with no session ID, or a store it cannot use lets the call through, with nothing on stderr and exit 0. The store is unusable when `HOME` is unset or not absolute, when `~/.config/ordo` or `~/.config/ordo/workflow-gate` is a symlink (a symlinked `~/.config` itself is followed), when the store folder's mode is not exactly 700, or on any file system error. Then the gate lets every call through, and the reminder repeats on every message, because no load can be recorded. The same holds when the folder is fine but the record cannot be written now: before the gate refuses a call, it writes a trial file in the store folder and removes it, and it lets the call through when the folder takes no new files, no data can be written (a full disk) or a folder sits at the record's name. The review-brief check also fails open on any error; it needs no session ID and no store.

Cost: the gate starts one more python3 process for each Bash, Edit, Write and NotebookEdit call, the review-brief check one for each Agent call, the reminder one per message and the record one per Skill call: about 30-50 ms each (about 30 ms measured on one Mac).

Known limits: the gate catches a skipped load, not a determined session. It is not a security boundary (same threat model as the guard, see SECURITY.md): a commit through an alias, a script on disk, `eval`, a variable, `exec git commit`, `"$(git commit)"` inside double quotes, `find -exec`, `env -S` or `git commit -m -h` (the `-h` is taken for help) is not seen, file writes through the shell pass, and the model can always load the skill. The review-brief check sees that a valid list is there, not that it is true or complete: `- all parked` passes, and so does `- not fixed`, because the hook reads the word and not its sense. A re-review by SendMessage is not checked. No eval case tests the gate; `scripts/test-workflow-gate.sh` and `scripts/test-review-brief.sh` test the hook script on stdin samples, and a live check before release (two short sessions) saw a Write and a `git commit` refused and then let through after the load.

## Goal discipline

Terms used by the architect text and `ordo:goal`:

- **Roadmap**: big-picture outcomes, ordered, months long, set by the user.
- **Goal**: one specific outcome for the current run.
- **Backlog**: the tasks of the current goal, in its plan; empty when the goal is done.
- **Low-priority list**: findings and ideas not needed for the current goal.
- **Lessons**: retro-proposed improvements to the working environment, kept for later review, never worked from.
- **Design**: how the system is built (the design document).
- **Spec**: what one piece of work must do, with acceptance criteria.
- **ADR**: a short record of one hard-to-reverse decision.

Three files, one purpose each: `ROADMAP.md` is worked from (current goal at the top, then the roadmap, then one line per done or cancelled goal); `LOW_PRIORITY.md` is worked from only when you promote an item; `LESSONS.md` is never worked from and is sorted only when you ask.

The plan of the current goal lives in the project at `docs/plans/<date>-<slug>.md`, so it survives a reboot and a compaction. The `## Current goal` section links it with a `Plan:` line right after the goal sentence, and the goal hook prints that line with the section.

Rules, in the `ordo:goal` skill and the reviewer agents (code-reviewer, qa, po):

- Round rule, counted per item: in rounds 1 to 3 only the nine keep categories send the item back to dev (security; real or personal data; data loss; money or runaway cost loops; false-green tests; irreversible or live-infrastructure change; unmet acceptance criterion; architecture; bug), and every `other` finding (style, structure, smells, nice-to-have) goes to the low-priority list once and never blocks, in any round; rounds 4 and 5 are not run automatically but go to you with what fails, what was tried, a best hypothesis and one recommendation (rerun dev or qa on a stronger model your environment names, for that round only, after your yes and only if you have access to it; change approach; or park); stop after round 5. A finding that is only about phrasing nothing relies on is tagged `wording` and never blocks in any round: the architect fixes a one-line one in a file the task already changed in the same round, otherwise it goes to the low-priority list once; a consult panel lists such points as a `Wording points: <n>` line (0 when none), never under the decisions for you. Reviewers tag each finding with one category and the architect never re-tags. `architecture` counts only with a quoted principle and its source (file and section), and `bug` (the code does the wrong thing or fails) only with the input or command, the wrong result against the expected one, and `file:line`; otherwise the tag is `other`.
- Triage before review: before dispatching `ordo:code-reviewer`, the architect sorts every item the dev report flags. A consequence of the change goes back to the same dev in the same round (not a review round), a decision goes to you (or the architect decides an implementation detail), and a deliberate deferral is recorded on the low-priority list or in the plan. "Flagged" covers anything the dev puts under Consequences, Outside scope, Not verified or Risks. Every `ordo:code-reviewer` brief then carries a `Dev-flagged items:` list: one list line per flagged item, each marked `fixed` (changed before this review), `decided` (settled by the architect for an implementation detail, or by you where the question rule sends it to you; an accepted "not verified" is decided) or `parked` (on the low-priority list or in the plan), or `Dev-flagged items: none` when no dev report is behind the review. A fix round reviewed by a new reviewer call lists the items of the latest dev report. A hook refuses a brief without a valid list (see Workflow gate).
- Side-request rule: when you ask for something off the current goal, the architect states the cost to the goal in one line and asks "now or park?"; park adds a low-priority entry.
- Principle check: before briefing a fix for a finding, and before any question reaches you, the architect names the design principle it touches (cited) or states that no stated principle is touched. A fix that would break one is redesigned at the boundary; a question that touches one is put to you as the design question first.
- Judging requirements: drop what you add that the goal does not need (the user's requests and reviewers' findings follow their own rules), raise a genuine issue first, even if nobody asked.
- Questions to you are plain language with exactly one recommendation you can accept with "yes": every question comes as `<n>. <question?> — Recommended: <answer>`. One exception: a grill or refine round of at most 4 questions, each a choice among fixed options, comes as Claude Code's question dialog (the AskUserQuestion tool), with the recommended option first and labelled "(Recommended)". A round of 5 or more questions, any question that needs an explanation or an open answer, and any session without the dialog (under `claude -p` and in evals) keep the numbered text. A dialog that timed out counts as unanswered: the architect never takes the recommendation for you. A question keeps its number for the whole goal and no number is reused, and one question holds one decision; only a plan shown in full is approved together with its limits, which the question then names.
- Retro: approved lessons go to the `LESSONS.md` of the project where the retro runs, replacing the 0.7.0 memory backlog entry. Each saved lesson starts with the date it was saved. A lesson about the plugin is tagged "ordo plugin"; you carry it to the plugin repo by hand, or turn it into an add-on with `/ordo:improve` (see Add-ons and the self-improvement loop).
- Hook: see Goal hook below.

## Reading settings

The ba reads what it relies on in full. Only when the reading set is large may it hand groups of whole files (or line ranges, for one huge file) to `ordo:reader` helpers. Four values control this:

| Key | Default | Covers |
|---|---|---|
| `reader_threshold_tokens` | 200000 | Estimated tokens (bytes/4) below which the ba reads everything itself |
| `reader_threshold_files` | 10 | File count up to which the ba reads everything itself |
| `reader_cap_tokens` | 80000 | Estimated tokens per reader group |
| `reader_cap_files` | 10 | Files per reader group |

Each key is a value setting that takes a positive integer (see Value settings), for example `ordo reader_threshold_tokens: 200000`. The first level that sets a key wins: the brief (the dispatch prompt the architect writes), then the project `CLAUDE.md`, then the global `~/.claude/CLAUDE.md`, then the default.

## Background runs

Helper agents that may take long start in the background, and ordo does not watch them: Claude Code's own subagent stall timeout (`CLAUDE_ASYNC_AGENT_STALL_TIMEOUT_MS`, default 10 minutes) ends a helper that makes no progress, and its completion notice arrives on its own.

ordo watches only the main session's own long shell commands. The session starts in the background any command it expects to take more than `long_run_seconds` (default 60 seconds), and any usually-slow kind whatever it expects (a full test suite, a build, an eval, or several test scripts or suites run in one command, even when each looks quick); a single quick command stays in the foreground. Each such command gets a watch: the script `plugins/ordo/skills/workflow/stall-check.sh`, started with the Monitor tool, does the checks without the model and wakes the session only on a `suspect:` or `note:` line. The session judges it busy or stalled and tells you a stall at once as `stalled: <cause>, <action>`; it may stop a stuck child process it can name, but stopping the command itself needs your yes. While a command runs, the session works on other tasks of the goal that do not depend on its result, and answers you when you write; it changes nothing in the checkout the command reads, and with nothing else to do it waits for the completion notice without polling. The rule lives in `ordo:workflow`. `ordo stall_watch: off` (see Switches) starts no watch (long commands still start in the background); the four brief rules for helpers (no `nohup ... &`, wait loops with a failure exit, no self-matching `pgrep -f`, no command waiting on input that never comes) stay on.

| Key | Default | Covers |
|---|---|---|
| `watch_check_minutes` | 5 | Minutes between two checks of a long command |
| `long_run_seconds` | 60 | Seconds a main-session command is expected to take, above which it starts in the background |

Each key is a value setting that takes a positive integer (see Value settings), for example `ordo watch_check_minutes: 5`.

Known limits:

- When Claude Code makes a call wait, the helper blocks the session, and in an interactive session only your Esc stops it.
- A live run of a hung command is not part of the plugin's tests.

## Parallel work

After you approve a plan, the tasks that depend on no other task start at once. The architect first puts the main checkout on the feature branch (the branch the plan's work collects on), then starts the devs together, each with the Agent tool's own worktree option (`isolation: "worktree"`): Claude Code gives each dev a separate worktree (its own folder and a branch it names, `worktree-agent-<id>`) from the feature branch, and each dev's report names its branch. Each works only in its own worktree; later devs for the same task (fix rounds, merges) work in that worktree. If a worktree cannot be created the architect says so in one line and does those tasks in sequence in the existing checkout, never silently. Spikes still create their worktrees by hand, so their branches keep their names (see Spike). A task lands when it is merged into the feature branch. A task that needs another task's output waits until that task has landed. Each task is reviewed when it finishes and lands one at a time, by merge, never rebase. Tasks that touch the same file meet at merge: the later task merges the feature branch into its own branch, resolves the conflicts and reruns its tests; a resolution that changed logic is reviewed again before it lands.

The session carries on without asking and comes to you only for a real decision: a paid run, a design choice or a gap in the spec. It puts all open questions in one message; tasks that do not depend on the answers keep running. One task, or a chain of dependent tasks, runs as before. Nothing is skipped: reviews, eval plans, your yes before a paid eval and your permission to commit all apply as without parallel work.

| Key | Default | Covers |
|---|---|---|
| `max_parallel` | 3 | Most helpers running at once |
| `max_parallel_tests` | CPU core count | Most test scripts running at once |

After plan approval, the `max_parallel` cap counts every helper started for the plan's work (dev, code-reviewer, qa, po), not only devs, and not the panel seats before approval; work beyond it waits. The devs of a spike (see Spike) count too.

Both are value settings that take a positive integer (see Value settings).

Known limits:

- No eval case tests parallel plan tasks (worktrees, merges). On a Mac with Homebrew git (measured on one Apple-silicon Mac) git cannot run inside the `claude plugin eval` sandbox, because the sandbox blocks reading Homebrew's git (`/opt/homebrew/Cellar`) and the Command Line Tools' git (`/Library/Developer/CommandLineTools`), and blocks the cache file Apple's `/usr/bin/git` writes. Worktrees and merges in parallel work are not tested by an eval.

## Spike

`ordo:spike` is for a request whose solution nobody knows yet: the work may not be possible, or there are several ways and you cannot tell which holds up. Instead of planning a build on a guess, the architect tries the approaches first, and builds only after a try works and you say yes.

How it runs:

- Proposal first. The architect proposes a spike when the solution is unknown (not when it is known), or you type `/ordo:spike`. It shows one message and starts nothing: the question, each approach, whether they run in parallel, the time limit, the worktree and branch of each approach, and a request for permission to create and commit on them. Your yes starts it; the same yes lets the architect stop a dev that is still running after the limit and remove the worktree folders after the ADR.
- One worktree per approach. Each approach gets its own worktree and branch `spike/<slug>-<approach>`, branched from the branch you are on, and one `ordo:dev` in spike mode (brief line `Mode: spike`): no tests, no review, edits only in its worktree, commits on its branch, and a report with a findings part.
- Parallel by default. The devs start together, within `max_parallel`; an approach beyond the cap starts when a running dev finishes and shares the same deadline. Sequential runs only when you ask for them or the proposal gives a reason.
- One time limit for the whole spike. At the deadline each dev is told to commit and report; `watch_check_minutes` later, a dev still running is stopped (its uncommitted work is lost).
- One ADR at the end, written with `ordo:decision` even when the limit cut the spike short: each approach, what was tried and what worked or failed, the branch names, and a recommendation (build this way, do not build, or inconclusive).
- Nothing is merged or pushed, and no reviewer, qa or po looks at spike code. The branches stay until you delete them; the worktree folders are removed after the ADR (a folder with uncommitted files stays). A "build" recommendation is followed by an offer to start `ordo:refine`; a "do not build" ADR hands nothing off.

The `spike` switch (see Switches) turns off only the architect's own proposals. `spike_minutes` sets the time limit; minutes in your prompt beat it for that one spike.

| Key | Default | Covers |
|---|---|---|
| `spike_minutes` | 30 | Minutes the whole spike may run; a positive integer (see Value settings) |

Known limits: the spike flow is rule text. Eval cases exist for the proposal (waits for your yes, no proposal for a known solution, none with the switch off, typed command with the switch off), the stop at the limit, the cap queueing, the dev's spike mode and the ADR after a stop, but they have not been run as paid evals yet; the other steps (worktree creation and its failure, the deadline wake, removing the worktree folders, the offer of `ordo:refine`) have no eval case. None of this is verified by behaviour yet.

## Project run

`/ordo:projectrun` builds several roadmap items you pick toward one group goal, as sub-goals of that one current goal. It has four parts: prepare, start, the run, the end.

Every project run works inside Claude Code's sandbox: the operating system limits what the run's commands, and every program they start, can change and reach. There is no switch to run without it; where the sandbox cannot be used, the start is refused. Your normal sessions do not change. A run needs git 2.38 or later and macOS, Linux or WSL2 (on Linux and WSL2 install `bubblewrap` and `socat`); native Windows is not supported.

**Prepare**, with you, one document at a time: the target branch (one question), the project spec, a design update only when the run changes structure, the project plan, each item's spec and plan back to back (an item spec is saved whatever its tier), one combined check of all item plans by the dev and po seats, then the run folder `docs/projectruns/<date>-<slug>/` (the item status index, the decision log with its excerpts, and `transcripts/`, which its own `.gitignore` keeps out of git). Every question comes as numbered text, never the question dialog. Commit these documents on the target branch before the start: the run's work begins from it.

What the run may reach is written in the project plan, each line alone on its line:

```
Sandbox network: api.example.com, *.example.org, localhost:5432
Sandbox local access: on
```

The first line names websites and single local ports; a local port named this way works only for programs that use the sandbox's proxy. The second opens every service on your computer and lets a test start its own server. Without these lines the run's commands reach no website and no local service, unless your own settings allow one (the launch summary lists those). The lines hold for all items, and changing the plan during the run changes nothing for that run.

**Start**, when you ask for it:
- Leftovers: the allow rules, the run marker and the sandbox settings a crashed run left are removed first.
- Checks: the start is refused, with every problem listed, when a document is missing or not approved, the combined check is missing, the target branch does not exist or is checked out in another worktree, the project's protected files (below) differ from the target branch's, `transcripts/` is not git-ignored, Claude Code does not trust the project folder, a run marker no run record explains is in `.claude/settings.local.json`, there is no fresh 7-day usage reading, the sandbox or git is not usable as above, or your `PATH` holds a folder where a script of the run could plant its own `python3` or `claude`.
- Trial: one short Claude session (Sonnet), which costs a little usage, runs the project's test commands and one commit inside the sandbox. What the sandbox blocks is named and refuses the start, so you find out before the run and not during it. A command that also fails without the sandbox is reported as already failing and refuses nothing (when you start a run again, you check that yourself). The whole trial may take 30 minutes; for slow tests ask for more (`--minutes <n>`). It cleans up after itself; only Claude Code's own transcript of the session stays. A trial that was killed leaves a worktree and a branch named `ordo-trial-<hex>`: `git worktree list` and `git branch --list "*ordo-trial-*"` show them, `git worktree remove -f -f <folder>` and then `git branch -D <branch>` remove them.
- Launch summary, one screen: items and dependencies, target and run branch, what the run may do and never does, what it may reach, which commands run outside the sandbox, which of your own settings widen it, what changed in this since the last launch, what the protection stops and does not stop, the allow rules (with the project's own test and lint commands, each a script of the project), the audit log's place, and the limits (per item the paid-eval case runs and wall time, the blocked-call limit that parks an item, default 5; the 7-day usage percentage at which the run stops, default 90; `max_parallel`). It ends with one question; only your explicit yes to it counts.
- Launch, after the yes: the run branch `projectrun/<date>-<slug>` is made from the target branch, the allow rules and the run marker `env.ORDO_PROJECTRUN` are written into the project's `.claude/settings.local.json`, the sandbox settings into a file in `~/.config/ordo/projectrun-sandbox/`, which no script of the run and none of the run's own allow rules can change, and the run starts as `claude --bg "<run prompt>" --settings <that file> --rc --permission-mode dontAsk`. The session runs in the background in your project folder on the run branch, and you can follow it through Remote Control (claude.ai/code and the Claude phone app). Do not change files or branches in the project until it ends: any session you open there runs under the run's guard and audit while the marker is set, though not in its sandbox. A call no allow rule covers is denied without a prompt.

**The run** first checks that the sandbox is really on, and stops before any work when it is not. It then follows the normal workflow (tiers, test-first, reviews, qa, po), with items in parallel within `max_parallel`, and asks you nothing:
- Helpers: each works in a worktree of its own that Claude Code makes. What git ignores (`node_modules`, a virtual environment) is not in it: a script of the project has to install it there, inside the sandbox, and the websites it needs must be in the plan.
- Parking: every point where the flow would wait for you (a po ESCALATE, review round 4, a design choice, a spec gap, a DISPUTED finding, a paid eval outside the launch limits, a call no allow rule covers, something the sandbox stops, a restructure) parks that item. It is logged in the decision log with its quoted context and listed in `parked.md`; the other items go on, and items that depend on the parked one wait. The run never answers a yes for you.
- Landing: a finished item (reviews approved, qa PASS, po ACCEPTED) gets the target branch merged in, then the full suite; red, it parks; green, the run's own script `land.py` merges it into the target branch, always as a merge commit and without checking the branch out. The script refuses a secret, a changed submodule and any change of a protected file: such an item parks and stays unmerged on its branch for you to look at. These merges are signed when your project signs commits, and run no commit hooks.
- Usage guard: the 7-day figure is read before the run and after each step; at or above your percentage, or with no fresh reading, the run stops cleanly (running items go back to `waiting`) and you can start it again from the same run folder, with a new trial and a new launch yes. A start without the guard needs one extra yes, logged.
- Notifications: a push notification goes out at a park, a stop and the end, holding only the run's name, item names and statuses.
- Paid evals run only from eval plans you saw in the prepare phase and inside each item's launch limits, and always with `--no-publish`.

**The end**: when every item is done, parked or held back by a parked one, the run runs the last full suite on the target branch and one run-level `ordo:po` acceptance of the group goal, writes `report.md` (items, blocked calls and audit chain, suite, acceptance, protected files that appeared and helper worktrees left behind, what the protection does not stop), merges the run branch with its records into the target branch (not when that would change a protected file; the report then says so), sends the finish notification and removes its allow rules, marker and sandbox settings. The group goal stays open until you read the report and confirm or cancel it.

What the run never does: `git push`, tags, releases, publishing, `git rebase`, `git commit --amend`, an edit of a protected file, or a yes in your place. The guard's run mode denies each attempt an agent types: it holds git to a closed list of subcommands and options, the ordo helpers to the run folder, and redirections to the project.

### What the sandbox stops and what it does not

Protected files are the settings files (`.claude/settings*.json`), git's config and hooks, project skills, agents and hooks, ordo add-ons, `.mcp.json` and every `CLAUDE.md`.

It stops a script, a test or any other command of the run from:
- changing anything outside the project (temporary folders apart);
- changing, renaming or deleting a protected file that is there at the launch, or making a new one at its usual place at the top of the project (macOS only, see Known limits);
- reaching a website or local service the launch summary did not list;
- widening these limits during the run.

Two commands run outside it: the removal of the run's own temporary permissions at the end, and `claude plugin eval`, only in a run with an eval plan you approved. **Eval cases run unprotected: they can do anything you can.**

It is not a guarantee. Claude Code's docs say the sandbox is not a security boundary and recommend a container or virtual machine for one. It does not stop these:
- The Edit and Write tools run outside it. The guard hook stops their edits of protected files, and the run's allow rules keep the others inside the project. A general `Edit` or `Write` permission in your own settings lets the run edit outside the project too, the sandbox settings file included; the launch summary lists it under `widens:`, so take it out before you start. Hooks and MCP servers are not covered either.
- A script can read files, some credentials included (for example the `gh` token).
- A script can change every other file of the project, git branches and history included; one that commits straight to the target branch bypasses the landing check. Look at what changed before you use the project: when a git setting names a project script (husky hooks, a filter), your own git runs it.
- A new protected file can appear in another folder, such as a `CLAUDE.md` in a subfolder. It does not land with an item, and the report names one left in your project folder.
- Your own sandbox exceptions and permission settings (extra folders, websites, `Edit`, `Write` and `WebFetch` rules) apply to the run too; the launch summary lists them.
- When the plugin itself lies inside the project, the run can change the script that runs outside the sandbox.

The guard and the allow rules stay on inside the sandbox; they catch an agent's typed mistakes. The audit log is how you find out afterwards.

**Audit log.** A hook, not the model, appends one line for every tool call of the run session and its helpers, with its outcome (`allowed`, `failed`, `denied` by the guard, the workflow gate or the review-brief check, `not completed`) and each helper's start and stop, each line chained to the one before by its SHA-256, to a file in `~/.claude/ordo/audit/`, outside the project. When it cannot write, it denies every later call and the run stops with a notification. The run copies the file into `transcripts/audit/` when an item closes and at the end, and commits its fingerprint and a redacted view; every blocked call goes into the decision log. Past the block limit the item parks. The log records what was called, not what the called program did, and lines written after the last copy, or a hook that stopped writing, can go unseen.

**7-day usage reading**, opt-in. Claude Code gives the 7-day figure only to your status line command. The skill shows a one-line change to your `statusLine` command that puts `usage_capture.py` in front of it (your command gets the same input, so your status line shows as before) and makes the change only after your yes. The script saves the figure to `~/.config/ordo/rate-limits.json` (mode 600); a reading 30 minutes old or older counts as none. The line points at the marketplace's copy of the plugin, which keeps its path across updates. Without a reading you may start without the usage guard, after one extra yes that goes into the decision log.

**Decision log.** Each choice made in your place (a park, a block, a stop, a start without the usage guard) gets an entry `D-<n>` with its quoted context in `excerpts/`, and the commit trailer `Decision: D-<n>` that ties commits to it (`add-commit` records the hashes after a landing); a fixed-pattern secret scan redacts keys, tokens and passwords in the entry and the excerpt before either is written. The transcript archive helper copies the run's transcripts into `transcripts/`; only their SHA-256 fingerprints are committed.

**When a start is refused**, the line names the problem and mostly the fix. The less obvious ones:

| The line speaks of | Fix |
|---|---|
| `extensions.worktreeConfig` | `git config --file <the file it names> --unset extensions.worktreeConfig`; settings in a `config.worktree` file (sparse checkout, for example) then no longer count |
| a git setting that leads to a file in the project that is not there | make the file, or take the include out of that git config |
| `CLAUDE_CONFIG_DIR` | set it to a full path, or unset it |
| a path that `cannot be write-protected` | a link there (a nested `.claude`, for example) leads to the folder with the worktrees or to the git folder: replace the link with a real folder |
| `a symlink to a git folder` | replace the link with the folder itself, or take it out of the project |

**Known limits:**
- Linux: nothing was run in a real Linux sandbox; all measurements are from macOS. Where a start cannot work, it is refused, never let through. On Linux a protected file that does not exist yet cannot be blocked, so a script can make one, also at the top of the project.
- Managed settings that reach Claude Code through claude.ai or a macOS profile, not as a file, are not read: they can loosen the run, and neither the start check nor the launch summary shows it.
- The first start of a run tries a test command that fails in the trial once more outside the sandbox. At any start git itself runs outside it. Scripts, git filters or hooks an earlier run changed could run there: look at an earlier run's changes first. A process an earlier run left behind could fake the trial's result, but not the run's own first check.
- In the project folder during a run, protected names inside dependency folders, files a `CLAUDE.md` is a symlink to and files git's config includes are read-only too, so reinstalling dependencies there can fail, and so can submodule commands.
- Landing check: an item that edits a file your `CLAUDE.md` is a symlink to parks. An item that points an ordinary folder link at a folder with its own `CLAUDE.md` lands, and so does a change in `.claude/commands`.
- Secret scan: the landing script reads an item's result, not each of its commits. An unquoted dotted value such as `password=my.pass1word` does not count as a secret, so that ordinary code (`token = self.token_v2`) does not park; a quoted one is caught.
- Several prepare-phase rules (an item spec saved whatever its tier, project plan approval, the project spec and design update steps, the combined check, the group goal close) rest on rule text and have no eval case.

## Difficulty and estimates

For Tier 1 and Tier 2 work (never Tier 0 or a plain question) the architect rates the task `normal` or `hard`, separate from the tier (the tier rates risk), on its own line `Difficulty: normal|hard — <reason>`; you can change the rating by saying so. Hard means a dev on its normal model will likely need more than one fix round (a subtle algorithm, many interacting edge cases, concurrency, an unfamiliar library). For a hard task with a dev step (`dev_helper_tier1` or `dev_helper_tier2` not off) it states once, in one line, the stronger model it recommends for `ordo:dev` from round 1 and goes ahead on it without waiting for an answer (Tier 2: in the message that asks you to approve the plan); every dev run of that task then uses that model, and code-reviewer, qa and po keep their own. If you object, later dev runs of that task use the normal model; with no stronger model named in its environment, it says so and uses the normal model. The round 4 and 5 yes is unchanged. A normal task gets no such line.

It then estimates review rounds, wall time and tokens (a total over helper runs), marked "guess" with the reason when there are no earlier figures, and at the end shows the estimate, the actual and the difference for each item. A Tier 1 task without refine puts the rating, the estimate and the stronger-model line in the first `ordo:dev` brief and in the final report; with refine, right after you confirm the spec; Tier 2 writes them in the plan file under `## Difficulty and estimate`. Tokens are shown whatever `eval_budget` says; an estimate holds no money figure. The history file is described under Usage log and feedback.

## Project type

| Key | Default | Covers |
|---|---|---|
| `project_type` | none (the question is asked) | `long_lived` or `prototype` |

Project `CLAUDE.md` only: a line in the global `~/.claude/CLAUDE.md` is ignored, so one answer never applies to every project. The first step of `ordo:refine` writes the line after your answer, at a Tier 2 goal only. It asks (once per project, with a recommendation) when the project has no `docs/design.md` and no recorded type. Answer long-lived: it writes `ordo project_type: long_lived`, runs `ordo:design`, and never asks again. Answer prototype: it writes `ordo project_type: prototype`, drafts nothing, and never asks again, whatever the next goal. Answer not sure yet: nothing is written, and it asks at the next Tier 2 goal.

`project_type` is a value setting (see Value settings); it takes exactly `long_lived` or `prototype`. A `project_type_goal` line, written by earlier versions, is ignored and no longer written. `/ordo:feedback` shows `project_type`.

Design checks. The seventh part of `docs/design.md`, Checks, names the project's linter and boundary checker (a tool that checks which module may use which), each with the command that runs it. A tool already on file is recorded as found, with the version read from the project; a missing one is proposed, with an exact pinned version, or marked "none available" with the reason. The skill never installs or configures anything: setting up a proposed tool is its own dev task in a plan you approve, and its boundary rules come from the layers part. `ordo:dev` runs the Checks commands (a tool marked proposed is skipped) and fixes the failures its own change caused; violations the project's own ignore list already covers are not its own. `ordo:code-reviewer` runs the same commands and blocks on a check still failing from the change as `[unmet acceptance criterion]`, in any round. When a dev hands back at the 1,000-line stop, or a fix needs code moved between modules, the architect writes a restructure task (same tests before and after, no behaviour change) and starts it only after your yes; it is Tier 2 when it crosses several modules. With no Checks part, nothing changes.

## Add-on settings

| Key | Default | Covers |
|---|---|---|
| `addon_max_lines` | 40 | Most lines per add-on file |
| `addon_scope` | global | `global`, `project` or `ask` (asked once per run): the folder every add-on change is written to |

Both are value settings (see Value settings), for example `ordo addon_scope: project`; `addon_max_lines` takes a positive integer.

## Add-ons and the self-improvement loop

An add-on is a short markdown file of bullet rules, named after one ordo skill or agent (`tdd.md`, `dev.md`), that adds to or replaces that skill's or agent's own rules for you. The base skills and agents are never edited, so plugin updates keep arriving and your changes stay small and reversible. Every skill and agent except `ordo:improve` and `ordo:coach` reads its own add-on files when it starts (the two settings above set the size limit and where new add-ons go).

Two places, one file per skill or agent in each:

- `~/.claude/ordo/addons/<name>.md`: global, for all your projects;
- `.claude/ordo/addons/<name>.md`: in the project.

Layer order: base, then global, then project. On a conflict the later layer wins; the earlier rule stays in its file untouched. A project add-on comes with the repository, like a project `CLAUDE.md`: you trust it as you trust that file, so read it before you work in a repository you do not know.

What no add-on can change, whatever it says: git permission, push, rebase, the guard hook, sending anything without your yes, and the yes before a paid eval.

`/ordo:improve` starts only when you ask for it and handles one lesson per run:

1. Lesson: you describe the behaviour to change, or pick one from a retro run in the conversation or a saved "ordo plugin" lesson in `LESSONS.md` (each shown with its date).
2. Coach screen: `ordo:coach` refuses a lesson that targets one of the things above, or reports one the base text or an add-on already covers; nothing is written and no paid run starts.
3. Your check of the case: the eval case is drafted, shown in full, and used only after your yes; after the yes it never changes.
4. Eval plan and your yes: the run is planned with `ordo:eval-plan` (stages, number of candidates, regression cases, budget, stop rule); no paid eval starts before your explicit yes.
5. Red check: the case must fail on the stack you have now; if it passes, it checks nothing and the run stops.
6. Candidates: the coach drafts candidate add-on files (2 by default, at most 3, as set in the eval plan), each one change from the current add-on.
7. Lesson round, 3/3: each candidate runs the case 3 times; a candidate below 3/3 is dropped.
8. Regression: each 3/3 candidate runs earlier accepted cases and the plugin's cases for the same skill or agent.
9. Your pick: a table shows each candidate with its results and diff; you pick one, reject all or drop the lesson. The add-on changes only after your pick.

You may decline the eval and accept a candidate anyway; it is then written as "not verified" and shown that way in the history.

Other things you can ask `/ordo:improve` for: the effective stack of a skill or agent (base, global and project rules in order, with the rules a later layer overrides marked); the history of an add-on (each saved version with its lesson and result); and a restore of a version you name (the file it replaces is saved to history first; restoring a "no previous add-on" entry removes the add-on, and you are warned before your yes). A run keeps its files next to your add-ons: lesson cases in `ordo/improve/evals/`, candidates in `ordo/improve/candidates/`, run results in `ordo/improve/runs/`, and add-on versions in `ordo/addons/history/`, under `~/.claude/` or the project's `.claude/`. After a verified change it offers a contributor PR (a draft, nothing sent without a further yes).

`improve-eval.sh`, the helper that writes the add-on and history files and starts the eval runs, is not in the usage log's script list: its runs are not logged.

Cost: paid eval runs happen only under an eval plan and after your yes. Declining the eval runs no paid eval; the coach still drafts candidates.

## Domain skills from other plugins or your project

A domain skill is a skill about your own subject (payment rules, an API style, a test naming scheme), not about how ordo works. ordo's agents can use one on top of ordo. A domain skill can live in three places:

- another plugin (named `plugin:skill`, for example `acme:pci-rules`);
- the project, in `.claude/skills/<name>/SKILL.md`;
- your user folder, in `~/.claude/skills/`.

One route brings a skill to an agent: the architect names it. Before it dispatches `ordo:dev`, `ordo:qa`, `ordo:code-reviewer`, `ordo:ba` or `ordo:po`, it checks the installed skills against the task. It puts each fitting skill in the brief as a `Domain skills:` line. When nothing fits, there is no line. Fix rounds and re-reviews repeat the line. An agent loads only the skills that line names and does not search the installed skills itself.

Every report of dev, qa, code-reviewer, ba and po has a `Domain skills:` line right after its Not verified part: the skills it loaded, `not loaded: <name>` for one that failed (the agent then carries on without it), or `none`. Later sections, such as one an add-on asks for, may follow it, and it is never folded into another section. The verdict or heading on the first line stays where it was.

To make sure a skill is always considered, add one line to the project `CLAUDE.md` or to `~/.claude/CLAUDE.md`:

| Key | Default | Covers |
|---|---|---|
| `domain_skills` | none | Skills the architect always considers, comma-separated |

A value setting (see Value settings), for example `ordo domain_skills: acme:pci-rules, error-messages`. The project line replaces the global line (no merge); a line with an empty list, an empty name or a name with a space is invalid. A listed skill is considered, not forced: it is named only when it fits the task, and one that is not installed is skipped with a one-line note, so a typo shows.

Who wins: ordo's protected rules (git permission, push, rebase, the guard hook, sending anything only after your yes, the yes before a paid eval) and its process (tiers, review rounds, a read-only agent staying read-only, the fields of a report) come first. A domain skill may add its own lines at the end of a report, but never removes, renames or reorders an ordo field. Your add-ons come next. The domain skill wins on its own subject, such as code style or test naming.

`ordo:reader` and `ordo:coach` do not use domain skills.

Caution: project skills come with the repository, like a project `CLAUDE.md`, so read them before you work in a repository you do not know. The read-only agents can still run shell commands, so a hostile skill is a risk that only your reading of it guards against.

Project skills are not eval-tested, because the eval sandbox does not load them; a manual live check covers them.

## Goal hook

The plugin also registers a SessionStart hook (matcher `startup|resume|compact`, script `plugins/ordo/hooks/goal_context.py`, python3, standard library only, read-only). `usage_log.py` is also registered on SessionStart and writes only when `usage_log` is on, and `workflow_gate.py` on every session start, where it removes the session's workflow gate record (see Workflow gate). `goal_context.py` always prints one line telling the main session to load `ordo:workflow` before its next reply (the line comes first, whatever else happens). It then reads `ROADMAP.md` in the project directory (the hook's `cwd`, else the process cwd) and finds the first line that is exactly `## Current goal`. When that section has content, it prints `ordo: current goal (from ROADMAP.md). Load the ordo:goal skill before your next reply.` followed by the section (up to the next `## ` heading), capped at 15 lines and 1200 bytes; a cut ends with `…(truncated, see ROADMAP.md)`.

In a project run (see Project run) the section holds a `Run: <run folder>` line and an `Items:` list. The hook then adds each item's live status (`waiting`, `running`, `parked` or `done`) at the end of its line, from the row of `<run folder>/index.md` whose spec path the line names. When the index is missing, unreadable, corrupt or outside the project, the list is printed as written. When the list would pass the cap, it is shortened to the items that fit and ends with `…(<n> more items, see <run folder>/index.md)`. Without those two lines the output is as above.

Apart from the `ordo: switched off:` line (see Switches), it prints only the workflow line when there is no `ROADMAP.md`, when it is unreadable or not UTF-8, or when the section is missing or empty. It fails open: any error means no output beyond the workflow line and the `ordo: switched off:` line (or nothing if even that cannot print), exit 0, nothing on stderr.

## Badge

A badge in your status line reads `◉ ordo` when the main session has loaded any `ordo` skill, and `○ ordo: not loaded` otherwise. Both texts are drawn in blue, `#7599F0`. It shows nothing else: no tier, no goal. It shows in the terminal only, in one of two places:

- On the first line of your status line, when that line starts with enough spaces for the badge and one more (7 for `◉ ordo`, 19 for `○ ordo: not loaded`), as a right-aligned line does. The badge takes the place of as many spaces as it is wide, so your text keeps its column and its colours, and no row is added.
- On its own row under your status line otherwise (your text starts at the left, has too few spaces or a tab before it, or there is no output). This row is not drawn when no row is spare under the status line (Claude Code's `maxRows` for it leaves none).

When Claude Code has fewer rows than your output takes (a very low terminal window), the badge is not drawn and your output is passed on unchanged.

- A load of any `ordo:<skill>` by the Skill tool counts, and so does a typed `/ordo:<skill>`. A skill of another plugin does not. A subagent's Skill tool call does not count, and neither does a failed or denied load.
- A typed `/ordo:<skill>` counts when Claude Code raises it as a typed command; a skill preloaded into a subagent (as `ordo:dev` and `ordo:qa` preload `ordo:tdd`) does not. Limit: a typed command that runs as a fork raises no such event, so it does not count.
- `/clear`, `/resume` and `/branch` reset the badge to `○ ordo: not loaded` until an ordo skill loads again. Compaction does not reset it.
- It works from Claude Code 2.1.346 on. Older versions are not supported or tested.
- It is an ordo "mod" (`plugins/ordo/hooks/badge.mjs`, registered under `modules` in `hooks.json`). A mod runs with your user permissions; this one reads and writes no files and makes no network calls.
- It has no `CLAUDE.md` switch. Turn it off through `/plugin` (disable the plugin) or with `disableAllHooks`.
- It replaces only spaces at the start of your first status line, never your text, and changes neither your status line script nor its settings.

## Usage log and feedback

Both are opt-in and local. `usage_log` is never named in the `ordo: switched off:` line. Nothing leaves your machine unless you read the exact text and say yes.

Usage log. With `ordo usage_log: on` (same two `CLAUDE.md` files and rules as the other switches; with no line it is off, the only default-off key) the plugin's hooks append one JSON line per event to `~/.config/ordo/usage.jsonl`. The file is created readable only by you. It is plain text, one JSON object per line. Only the plugin's own skills, agents and scripts are logged, by their own names, with one exception: any Bash command that the guard would block writes a `guard` line (family and session code only), whether or not it runs an own script. A call to anything else writes nothing.

Line kinds (each line also has `time` and `kind`):

| `kind` | Written when | Other fields |
|---|---|---|
| `start` | a session starts with source `startup` or `clear` (`resume` and `compact` write none) | `session` |
| `settings` | right after each `start` line | `settings`, `session` |
| `end` | a session ends | `session` |
| `skill` | an own skill loaded through the Skill tool finished, failed, was aborted or was denied | `name`, `result`, `version`, `off`, `session`, `call` |
| `script` | an own script run through the Bash tool finished, failed, was aborted or was denied, or one started through the Monitor tool was started, failed, was aborted or was denied | `name`, `result`, `version`, `off`, `session`, `call`; `via` on a Monitor launch |
| `agent` | an own agent finished (the one line of a successful agent that counts as a run), or an Agent call of an own agent failed, was aborted or was denied | `name`, `result`, `version`, `off`, `session`; `agent` and `verdict` on a finish; `call` on a failed, aborted or denied call |
| `agent-start` | an own agent started | `name`, `session`, `agent` |
| `launch` | an Agent call of an own agent returned (for a background agent that is at launch) | `session`, `agent`, `call`, `round` |
| `ask` | Claude Code asked you for permission to run an own skill, agent or script | `target`, `name`, `version`, `off`, `session`, `call` |
| `call` | an own skill, agent or script is about to run | `target`, `name`, `session`, `call` |
| `guard` | the Bash guard blocked a command | `session`, `family` |

Fields (a line holds only these, nothing else):

- `time`: UTC, ISO format.
- `kind`: one of the kinds above.
- `name`: the skill, agent or script name; a script by its file name without directory and extension (`stall-check`, `usage-report`).
- `target`: on `ask` and `call` lines only: `skill`, `agent` or `script`.
- `result`: `ok` (the call finished), `failed` (it failed), `aborted` (it ended as an abort by the process) or `denied` (Claude Code refused it in auto mode). Only on `skill`, `script` and `agent` lines.
- `round`: the number in "Round N" of the agent's brief (at most 3 digits), on `launch` lines; absent when the brief has none.
- `version`: the plugin version.
- `off`: the keys of the 14 switches that are off (not `usage_log`).
- `session`: a short one-way code made from the session ID; never the ID itself. It pairs a `start` line with the next `end` line of the same session (session length). With no session ID in the payload the line has no `session` and no `call`.
- `call`: a short one-way code made from the session ID, the tool name and the tool input; never the command or any input itself. The same call in two sessions gets two codes. It links the `call` line, the `ask` line and the outcome line of one call.
- `agent`: a short one-way code made from the agent's ID; never the ID itself. It links the `agent-start`, `launch` and finish lines of one agent.
- `verdict`: one word (APPROVED, CHANGES, PASS, FAIL, ACCEPTED, REJECTED or ESCALATE), taken from the first non-blank line of a `code-reviewer`, `qa` or `po` reply, on a finish line. A reply that starts any other way gives no verdict; an agent that reports through the SubagentHandback tool may leave none.
- `family`: the rule family of a block by the Bash guard (`rebase`, `pull-rebase`, `force-push` or `rm-recursive`), on `guard` lines.
- `via`: the word `monitor`, on a `script` line written for a Monitor launch; Bash runs have no `via`.
- `settings`: on `settings` lines, a list with one entry `{"key", "level", "value"}` per valid `ordo` line in the project `CLAUDE.md` (`level` `project`) and in `~/.claude/CLAUDE.md` (`level` `global`). A key set at both levels gets one entry per level. Only the 15 switches (value `on` or `off`) and the 13 value settings are written (`project_type` only from the project file). Numbers are written as text (`"7"`), and `domain_skills` as a list of names. A `domain_skills` entry is left out when any of its names is not a plain lower-case skill name (`name` or `plugin:name`, letters, digits, `-` and `_`, each part at most 64 characters). Invalid lines, other keys (such as `project_type_goal`) and any other text of the files are never written.

Run time is not a field: the summary works it out as the finish time minus the start time of the same agent code, in whole seconds.

What is counted:

- A skill counts only when it is loaded through the Skill tool; a skill read or used in any other way is not counted.
- A plugin script (`stall-check`, `usage-report`) counts by its file name only, and only when the Bash tool runs it or the Monitor tool starts it (its absolute path, resolving to a script file under the plugin's `skills/<dir>/`, is the first word of a command segment, alone or behind `sh`, `bash`, `zsh`, `python` or `python3`; a relative path, an unexpanded variable or a `K=V` prefix is not counted; only the first line of the command is read). Neither the command text nor the script arguments are written. A Monitor launch of an own script counts as a run when it starts; its outcome is not reported, because Claude Code sends no hook when a Monitor ends.
- A run is a line with result `ok`, `failed` or `aborted`; for an agent it is the finish line, or a failed or aborted Agent call. The `agent-start` and `launch` lines are never runs.
- "Not allowed" is a call that was asked for permission and never ran. It also counts a prompt left unanswered until the session ended. "Cancelled" is a call that started, was never asked about and never reported an outcome, so you stopped it or the session ended (a killed session counts as cancelled). Claude Code reports neither of them, so the not-allowed count from a rejected or unanswered prompt and the cancelled count are inferred. An abort by the process is `aborted`, never cancelled. A denial in auto mode is reported: it is written with result `denied`. "Not allowed" never counts an auto-mode denial; "denied (auto mode)" is its own count and means Claude Code in auto mode refused the call (you did not). A denial settles the earlier prompt of the same call, so the call is counted once, as denied.
- A call that you allowed and then stopped while it ran looks like a rejected prompt, so it counts as not allowed, not as cancelled; the two cannot be told apart.
- An agent that started and never finished shows as "started, never finished": it is still running, was killed with the session, or was a background agent you stopped after launch (that stop shows only this way).

The summary of `ordo:feedback` (see below) shows, per own skill, agent and script: runs, failed, aborted, asked, ran, not allowed, denied (auto mode) and cancelled (agents also started, never finished), plus counts per verdict and guard family, agent run times and session length; a script that was started through Monitor shows "started through Monitor M (outcome not reported)", M being its Monitor launches. The codes are used to pair lines and are never printed.

Never logged: prompt text, agent output (apart from one verdict word), error text, the reason of a denial, permission suggestions, command text, script arguments, the interrupt flag itself (only the result `aborted` is written), code, file names (other than the name of an own script), paths, project names, the session ID, the agent ID, the tool input, and the names of skills, agents and scripts that are not the plugin's own (except the skill names you list in your own `ordo domain_skills:` line, which the `settings` line writes).

Lines older than 90 days are removed the next time a line is written, and the summary ignores them. To read the log, open it with any editor or `cat`, or say `show my usage` (the `ordo:feedback` skill prints the summary). To clear it, ask the `ordo:feedback` skill in words (for example "clear my usage log"): it shows the path, the line count and the period, and deletes only that file after your yes. To turn logging off, set the line `ordo usage_log: off` in your project `CLAUDE.md` or in `~/.claude/CLAUDE.md` (the skill shows you the line; it edits no `CLAUDE.md`); the existing file stays until you clear it. The hooks make no network call and spawn no process; they fail open and print nothing.

Estimate history. With `usage_log` on, one more file is written next to the usage log: `~/.config/ordo/estimates.jsonl`, one line per finished Tier 1 or Tier 2 task (accepted, or closed by you; not an aborted one), holding the difficulty (`normal` or `hard`), the tier, the estimate and the actual for rounds, seconds and tokens, the actual working time (`act_work_seconds`: wall time minus the time spent waiting for your answers, in seconds, or `unknown`; absent on older lines), plus the time. It holds numbers and those words only: no task text, file names, paths or project name. The script `plugins/ordo/skills/workflow/estimates.py` writes it from checked values (anything else is refused), the file is mode 600, and lines older than 90 days are removed each time a line is appended. With `usage_log` off or unset the file is not created or changed. Before each estimate the architect reads the file whenever it exists, whatever `usage_log` says, and bases its figures on the pairs in it. A failure to write it never stops the task. It is not part of the usage log: "clear my usage log" does not delete it, `ordo:feedback` does not show it, and `usage.jsonl` keeps its own fields. To delete it, remove it by hand: `rm ~/.config/ordo/estimates.jsonl`.

Workflow gate record. Whatever `usage_log` says, the workflow gate (see Workflow gate) keeps one small file per session in the folder `~/.config/ordo/workflow-gate/` (mode 700; made when missing, with `~/.config/ordo` and `~/.config` when those are missing, as empty folders). It is written when the main session loads `ordo:workflow`, is named by the first 16 hex digits of the SHA-256 of the session ID (never the ID itself), has mode 600 and holds only the time it was written (seconds since 1970): no prompt text, command, path, project name or session ID. It is removed at every session start and at session end. Before the gate refuses a call, it also writes a trial file there, with the same content, and removes it at once. Each write also deletes records older than 30 days and the temporary files a killed write left (older than a minute); other files in the folder are left alone. With `ordo workflow_gate: off` none is written. It is not part of the usage log: "clear my usage log" does not delete it, `ordo:feedback` does not show it, and `usage.jsonl` is unchanged. To delete it, remove the folder by hand: `rm -r ~/.config/ordo/workflow-gate` (a running session then has to load `ordo:workflow` again before its next edit or commit).

`/ordo:feedback` runs only when you start it (nothing in the plugin starts it for you). It asks three plain questions (what happened, what you expected, anything else), builds a report with the labels of the bug template, adds the list of all 15 switches and the 13 value settings with their level (`project`, `global` or `default`; never a file path; whether or not `usage_log` is on), adds a usage summary when `usage_log` is on (you can drop it), removes paths, e-mail addresses and the terms of `~/.config/ordo/private-terms.txt` (best effort), prints the full text and sends nothing until you answer yes to that exact text. A GitHub issue is public and permanent. After a yes it sends with `gh issue create` when `gh` is installed, otherwise it prints the text and the new-issue link for you to paste. The repository address is read from the `repository` field of `plugin.json` (`https://github.com/gfarkas-ep/ordo`); when that field is not set, nothing is sent and the text is only printed. "Show my usage" prints the summary and sends nothing.

## Terms

Words ordo uses in its replies and reports, in plain language.

- **Architect**: the main Claude Code session. It plans, sets the test seams and delegates; the agents do the coding, reviewing and checking.
- **Tier 0, 1, 2**: how much process a change gets. Tier 0 changes no behaviour (a typo, a version raise) and is done directly. Tier 1 changes behaviour: test first, one review at the end. Tier 2 is hard to reverse or touches security, real data, a contract or several modules: spec, plan review, a review after each task, then qa and acceptance started together; the findings of both go into one fix, and only the failed check runs again (the passed one too when the fix changes what it accepted).
- **Spec, AC**: the spec says what one piece of work must do; each AC (acceptance criterion) is one testable "Given ..., when ..., then ..." line in it.
- **Seam**: the public boundary a test checks behaviour at, without reaching inside the code.
- **Cheapest real test**: the cheapest test that could prove an idea wrong, run before anything is built on it.
- **Consult panel**: dev, qa and po review a plan before any code exists; the architect sums up and you approve.
- **Mode A, Mode B**: an agent's two jobs. For `ordo:po`, Mode A is a panel seat and Mode B is accepting finished work; for `ordo:ba`, Mode A drafts the spec and Mode B revises it with your answers.
- **Round N**: the count of review passes on one item. Rounds 1 to 3: only keep-category findings send the work back. Rounds 4 and 5: the architect asks you instead of sending it back again.
- **Keep categories**: the nine kinds of finding that always block: security; real or personal data; data loss; money or runaway cost loops; false-green tests; irreversible or live-infrastructure change; unmet acceptance criterion; architecture (breaks a stated design principle); bug (the code does the wrong thing or fails, or breaks a caller the diff did not touch, shown with the input, the wrong result and `file:line`).
- **`[other]`, `[wording]`**: tags for findings outside the keep categories. `[wording]` is the phrasing of a message, comment, doc or name nothing relies on; `[other]` is anything else (style, structure, smells, nice-to-have). Neither ever blocks.
- **Verdicts**: code-reviewer returns APPROVED or CHANGES, qa returns PASS or FAIL, po returns ACCEPTED, REJECTED or ESCALATE (a question only you can answer). DISPUTED (kept) means a reviewer kept a finding after the architect disagreed with it; it goes to you.
- **False-green test**: a test that passes when the behaviour is wrong.
- **Over-pin**: a test that pins one-off wording or a one-time decision no caller relies on; it is removed in the same round.
- **`— Recommended:`**: the answer after each question to you; say "yes" to accept it, or say what you want instead.
- **Low-priority list, lessons**: `LOW_PRIORITY.md` holds findings and ideas the current goal does not need, worked on only when you promote one; `LESSONS.md` holds improvement ideas from a retro, never worked from directly.
- **Eval plan**: the cases, expected pass rate, time (and cost, unless switched off) and stop rule of a paid eval run, shown to you before it starts; nothing runs without your yes.
- **Stall watch**: the check on a long background command the main session started itself (helpers are covered by Claude Code's own stall timeout). `suspect:` means no visible progress, and `stalled: <cause>, <action>` is what the architect tells you when it judges the command stuck.

## Notes

- The `tdd` examples are in Python. The method is language-neutral.
- Agents load your global and project `CLAUDE.md` when they start, so project rules apply to them too.

## Credits

Reused sources (text copied or adapted, licence kept):

- [mattpocock/skills](https://github.com/mattpocock/skills): the `tdd`, `diagnose` and `grill` skills are adapted from it. MIT; each skill keeps its `LICENSE` file.
- [forrestchang/andrej-karpathy-skills](https://github.com/forrestchang/andrej-karpathy-skills): sections 1-4 of `claude-md/CLAUDE.md` are adapted from its `CLAUDE.md`. MIT per its README (no LICENSE file there); see `claude-md/LICENSE-andrej-karpathy-skills`.

## Licence

Community conduct: see `CODE_OF_CONDUCT.md`.

MIT, see `LICENSE`. Third-party parts keep their own licence files. Contributions are accepted under the same licence, see `CONTRIBUTING.md`.
