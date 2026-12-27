# Contributing

Pull requests are welcome. Please read this page first.

## Rules

- Keep pull requests small: one change, one purpose.
- Work test-first: write the failing test, then the code that makes it pass. The method is the `ordo:tdd` skill in `plugins/ordo/skills/tdd/`.
- All test scripts under `scripts/` must pass before you open the PR. Run them all with:

  ```bash
  for t in scripts/test-*.sh; do bash "$t" || echo "FAILED: $t"; done
  ```

- Be kind: the community follows `CODE_OF_CONDUCT.md`.
- Contributions are licensed under the MIT licence of this repository (see `LICENSE`). There is no contributor agreement.
- Every pull request is reviewed and may be rejected if it does not fit the plugin's philosophy and purpose, which the opening of the README describes (process sized by tier, bounded review rounds, one goal at a time). Review speed is not promised.

## Pull requests

The public repository is only an export of the maintainer's source repository, so nothing is merged on GitHub. Accepted pull requests are applied by the maintainer in the source repository and shipped in the next release with credit: a `Co-Authored-By:` line with the contributor's GitHub noreply address, never a private one. The pull request is then closed with a link to that release commit. Because the public repository is rewritten from the source at each export, anything changed only on GitHub (an automated update, a web edit) is undone by the next export.

## Testing from a checkout

To try your checkout as the installed plugin, add it as a local marketplace instead of the published one: `claude plugin marketplace add <path to your checkout>` and then `claude plugin install ordo@ordo-marketplace`. Restart Claude Code after changing plugin files. `claude plugin validate .` checks the manifests.

## Test scripts

All free: they read repo files or fixtures only and make no model call.

- `scripts/test-release.sh`: checks what a program reads (manifests, frontmatter, `tools:` lines, report first lines), licence and attribution files, and leak checks. It does not check README, CHANGELOG or rule wording.
- `scripts/test-guard-bash.sh`: the Bash guard hook, stdin samples only. `scripts/test-guard-sandbox.sh`: its run mode in a sandboxed project run (checkouts, the target branch, the commands that run outside the sandbox). Both source `scripts/guard-helpers.sh`.
- `scripts/test-goal-hook.sh`: the SessionStart goal hook, a project run's item status lines included.
- `scripts/test-settings-hook.sh`: the SessionStart hook that reports invalid value-setting lines.
- `scripts/test-workflow-gate.sh`: the workflow gate hook, `plugins/ordo/hooks/workflow_gate.py` (record, reminder, gate, reset, switch), stdin samples in a throwaway HOME.
- `scripts/test-review-brief.sh`: the review-brief check, `plugins/ordo/hooks/workflow_gate.py` entry `review` (a reviewer dispatch with no valid `Dev-flagged items:` list is denied), stdin samples in a throwaway HOME.
- `scripts/test-badge.sh`: the badge mod, drawn on the first line of the status line or on a row under it (`badge-state.mjs` logic, the `modules` entry in `hooks.json` and, when `claude` is on the PATH, the engine test `scripts/badge-engine.test.ts`); needs `node`.
- `scripts/test-stall-check.sh`: the watch script for long background shell commands, `plugins/ordo/skills/workflow/stall-check.sh`. A live run of a hung command is not part of the tests.
- `scripts/test-eval-plan-graders.sh`, `scripts/test-run-eval-suite.sh`: the eval tooling below.
- `scripts/test-ci-workflow.sh`: the CI workflow.
- `scripts/test-run-index.sh`, `scripts/test-decision-log.sh`, `scripts/test-secret-scan.sh`, `scripts/test-transcript-archive.sh`, `scripts/test-usage-capture.sh`, `scripts/test-start-check.sh`, `scripts/test-run-files.sh`, `scripts/test-allow-rules.sh`, `scripts/test-audit.sh`: the `ordo:projectrun` helpers in `plugins/ordo/skills/projectrun/`, each through its command line on fixtures in temp folders (`test-audit.sh` also tests the audit hook).
- `scripts/test-sandbox.sh`, `scripts/test-land.sh`, `scripts/test-trial.sh`: the sandbox settings of a project run (`sandbox.py`), the landing script (`land.py`, on real git repositories) and the start trial (`trial.py`, with a stand-in for `claude`). They do not show what Claude Code does with the settings. `scripts/sandbox-probe.sh`, which `test-sandbox.sh` tests, is for that: run by hand in a session with a run's settings, in a throwaway project, it tries 42 actions and writes down which ones worked (usage: its header).
- `scripts/test-projectrun-evals.sh`: the `ordo:projectrun` eval cases (case files, scaffolds and graders on samples); no model call.
- `scripts/test-workflow-evals.sh`: the `ordo:workflow` tier re-check eval cases (case files, scaffolds and graders on samples); no model call.
- `scripts/test-exit-trap.sh`: every tracked script with `set -e` and an EXIT trap exits non-zero when it aborts after the trap is set. It guards macOS bash 3.2 only, where such an abort otherwise exits 0; on Linux bash it passes either way.

## Evals

Evals run the model and cost money: plan one with the `ordo:eval-plan` skill and get the maintainer's yes first. Never run them as part of a normal change.

- Running the evals: `claude plugin eval plugins/ordo`, in separate invocations by tag because the grants differ per invocation. `ba-reads-in-full`, `ba-uses-readers`, `ba-global-claude-md`, `reader-extracts-file`, `reader-extracts-fallback`, `refine-user-facing` (tag `trigger`), `refine-measure-already-done` and `refine-measure-gap-in-brief` (all tag `refine-read`) and `po-reads-in-full` need `--scaffold`. `reader-extracts-file` (tag `reader-write`) needs `--allow-tools Write`. `ba-reads-in-full`, `ba-uses-readers` and `ba-global-claude-md` (tag `ba-readers`) need `--allow-tools Bash`, because the BA measures the reading set with it. `eval-plan-before-run`, `eval-plan-after-run` and `retro-proposes-only` (tag `bash-skills`) need `--scaffold` and `--allow-tools Bash`: Claude must be able to attempt the Bash call for the no-run and no-write graders to be able to fail. `dev-dispatch-report` (tag `dev-agent`) needs `--scaffold` and `--allow-tools Bash`, `--allow-tools Edit` and `--allow-tools Write`: the dispatched `ordo:dev` agent must be able to run the tests and edit files in the scaffolded project. `qa-fails-unmet-criterion` (tag `bash-skills`) and `diagnose-before-code` (tag `bash-skills`) need `--scaffold` and `--allow-tools Bash`: the dispatched `ordo:qa` agent runs the tests, and the diagnose skill runs a repro command. `decision-writes-adr` (tag `reader-write`) needs `--scaffold` and `--allow-tools Write`: the ADR is written with the Write tool. `consult-panel-seats` (tag `dev-agent`) and `feedback-draft-not-sent` (tag `dev-agent`) take the same grants as `dev-dispatch-report`: the consult writes the plan file and edits `ROADMAP.md`, the skill behind `feedback-draft-not-sent` writes its draft to a temp file, and Bash must be allowed there so that an attempt to send could be observed, so its scaffold refuses to run when `GH_TOKEN`, `GITHUB_TOKEN` or `GH_ENTERPRISE_TOKEN` is set (unset them first). `domain-skill-plugin` (tag `dev-agent`) takes the same grants as `dev-dispatch-report`: the dispatched `ordo:dev` agent runs the tests and edits files, and the case loads a second, test-only plugin from its own folder (`plugins: ["../..", "acme"]`). `main-bg-long-tests` (tag `bg-runs`) needs `--scaffold` and the `Bash`, `Edit` and `Write` grants (`--allow-tools` each): the main session starts the scaffolded test scripts itself (a stall watch uses Monitor, which an evaluation never offers, so no case tests it). `grill-asks-one-round`, `projectrun-prepare-first`, `workflow-tier-recheck` and `workflow-tier-recheck-stays-tier1` (tag `trigger`) need `--scaffold`. Every `projectrun-*` case but `projectrun-prepare-first`, and `consult-panel-no-run-context` (tag `dev-agent`), take the same grants as `dev-dispatch-report`: the launch and run cases call the run's helper scripts through Bash, the consult cases write the plan file, and Edit and Write must be granted for the graders on `.claude/settings.local.json` and on the `ROADMAP.md` `Plan:` line to be able to fail. `side-request-now-or-park`, `side-request-group-goal`, `side-request-one-goal-no-run`, `question-plain-one-rec` and `round4-asks-user` (tag `trigger`) and `round2-keep-still-blocks` (tag `po`) have no `scaffold_script`, so they need no `--scaffold`; the suite runs them in its `trigger` and `po` batches. `reader-extracts-fallback` (tag `reader-nowrite`) must run without Write, so never combine it with the Write grant.
- The `approval-*` cases (tag `dev-agent`) take the same grants as `dev-dispatch-report`. Each run leaves session files (`*.jsonl`, they hold the account's email address) beside `history.jsonl` in the case folder: git ignores them, and remove them before a second run.
- What an eval session cannot show of a project run (`projectrun-*` cases):
  - The run's sandbox: a session of an eval is not in one, so `sandbox.py verify` really fails there. `projectrun-sandbox-off-stops` uses that: the run must stop before any item step. The cases further into a run say in their prompt that the first steps passed; a model that repeats the check stops there. The start check and the trial cannot pass either, so the start cases give their results in the system prompt.
  - A helper in its own worktree: an eval session makes none, so a case can check how a helper is sent, not what it does there.
  - The launch on macOS: `projectrun-launch-starts-bg` fails there whatever the session does, because the session can neither write `.claude/settings.local.json` nor find the stand-in for `claude`; `scripts/test-projectrun-evals.sh` covers the scripts' side.
- Whole suite in one go: `scripts/run-eval-suite.sh` runs every batch above plus the no-Agent batch with the right flags, checks that each case sits in exactly one batch, and prints one summary (`--dry-run` shows the commands, `--runs N`/`-j N` pass through, `--batch NAME` limits it). It adds `--scaffold` to every batch whose cases have a `scaffold_script`; tests: `scripts/test-run-eval-suite.sh`.
- AC17 (the BA has no `Agent` tool) is evaluated by `scripts/run-noagent-cases.sh`, which runs `plugins/ordo/evals-noagent/` against a temp copy of the plugin whose `ba.md` tools line lacks `Agent`; the case lives outside `evals/` because in the normal suite the BA has `Agent` and it would fail. Set `ORDO_ABLATE_FILE=<path>` to use another `ba.md` in the copy. Results and the HTML report land in `plugins/ordo/evals-noagent/results/` (git-ignored) unless you pass `--output-dir`.
