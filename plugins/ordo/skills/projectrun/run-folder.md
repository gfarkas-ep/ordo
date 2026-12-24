# Run folder (ordo:projectrun)

Each project run keeps its records in `docs/projectruns/<YYYY-MM-DD>-<slug>/` in the project, committed on the run branch, in the project root only: a helper's worktree on an item branch or the target branch does not have the run's current records. `run_index.py init` creates the skeleton.

## Layout

| Path | Holds | Written by |
|---|---|---|
| `index.md` | the project plan link, the live status table (below), the ADR links | main session only |
| `decisions.md` | the decision log, entries `D-<n>` | main session |
| `excerpts/` | one context excerpt per log entry, `D-<n>.md` | main session |
| `evals/` | per item: the eval plan shown in prepare with its launch limits (`<item>-plan.md`), the results JSON (`<item>-<k>.results.json`) and the comparison (`<item>-<k>.comparison.md`) of each eval run; format: `run.md`, `## Evals inside a run`. An approved eval plan here at the launch is what lets the run's evals run outside the sandbox | main session; the results JSON by the eval command |
| `parked.md` | each parked item with its reason and log ID | main session, through `run_files.py park` |
| `fingerprints.sha256` | the SHA-256 of each archived transcript and audit copy, `shasum -a 256` lines with paths relative to the run folder | main session |
| `transcripts/` | archived session and helper transcripts; git-ignored by the folder's own `.gitignore` (`/transcripts/`), never committed | main session |
| `transcripts/audit/` | copies of the run's audit file (`audit.py copy`), under the same ignore; never committed | main session |
| `audit-chain.txt` | the audit file's genesis hash (`start_check.py genesis`) and, per copy, its line count and last chain hash | launch, then main session |
| `audit-view.txt` | the redacted view of the latest audit copy (`audit.py view`), committed; not verifiable against the chain. A helper's lines show its item: its first `git switch` names a branch of it | main session |
| `report.md` | the final report, written when the run finishes or stops, and once more when the run branch could not land; it also names the protected files that appeared and the helper worktrees left behind; not in the skeleton | main session, through `run_files.py write` |

Specs, plans and ADRs stay in `docs/specs`, `docs/plans` and `docs/decisions`; the index only links them.

## Single writer

Only the main session that runs the project writes `index.md`, through `run_index.py`. Dev, reviewers, qa and po never write it, and item branches never touch it. `run_index.py set` locks the run folder and replaces the file whole, so two calls cannot corrupt it and a reader sees the old or the new file, never half. The ADR lines under `## ADRs` are added in the prepare phase, by hand; the run session never edits the index by hand (it sits in a `claude --bg` shared checkout where Edit and Write are refused: it writes root files only through the helpers, `run.md`) and never edits the status table by hand.

## Transcript archive

The run archives transcripts itself with `transcript_archive.py` beside this file; no hook does. When the run ends (`run.md`, `## End of the run`), it archives its own session so far and that session's helpers, all under `run`; nothing is archived when an item closes or at a stop, so a stopped, crashed or killed session's transcripts are not in the archive.

```
python3 -I transcript_archive.py archive <run-folder> <item> <transcript> [<helper-transcript> ...]
python3 -I transcript_archive.py verify <run-folder>
```

- A session's transcript is `~/.claude/projects/<project-dir>/<session-id>.jsonl`; its helpers' are `~/.claude/projects/<project-dir>/<session-id>/subagents/agent-<id>.jsonl`. Pass only the run's own sessions; the `.meta.json` files beside the helper transcripts are not archived.
- `archive` copies each file byte for byte (never parsed, streamed) into `transcripts/<item>/` under its own name; a name already there gets a numbered suffix (`agent-a1-1.jsonl`), nothing is overwritten. It then appends one line per copied file to `fingerprints.sha256`, `<sha256>  transcripts/<item>/<name>` (adding a missing final newline first), and prints each archived path once its line is written. The append holds a lock on that file so a partial write of one call is never interleaved with another's. `cd <run-folder> && shasum -a 256 -c fingerprints.sha256` checks the same lines.
- Refused with exit 2, nothing copied: a source that is a symlink, not a regular file, or not under `~/.claude/projects/`; a bad item name; a run folder whose own `.gitignore` is a symlink or not a regular file, or does not ignore `/transcripts/` (a line `/transcripts/`, `/transcripts`, `transcripts/` or `transcripts`, trailing spaces allowed, no leading space, and no `!` line after it: the check fails closed); a `transcripts/` or item folder that is a symlink.
- A copy that fails exits 1: that file gets no fingerprint line and no partial copy; the other files of the call are still archived. A failed write of `fingerprints.sha256` also exits 1, prints no path and removes that call's copies.
- `verify` rechecks every fingerprint line and prints `changed: <path>`, `missing: <path>` or `bad line <n>` for each problem (exit 1); when all match, one `ok:` line (exit 0).
- The run commits `fingerprints.sha256` with its records; `transcripts/` is never committed. Archived transcripts stay until the user deletes them.

## Status table

```
## Status

| item | status | spec | plan |
|---|---|---|---|
| login | waiting | docs/specs/2026-12-20-login.md | docs/plans/2026-12-20-login.md |
| search-v2 | running | docs/specs/2026-12-20-search-v2.md | docs/plans/2026-12-20-search-v2.md |
```

To parse it (the goal hook does this itself, without importing `run_index.py`):

1. Find the one line that is exactly `## Status` (trailing spaces allowed). None, or more than one: corrupt.
2. Skip blank lines. The next line is the header: its cells are `item`, `status`, `spec`, `plan`, in that order.
3. The next line is the separator: four cells of dashes, each with an optional `:` at either end.
4. Each following line that starts with `|` is a row; the table ends at the first line that does not start with `|` (or at the end of the file). At least one row.
5. A row starts and ends with `|` (trailing spaces allowed). Cut the first and last `|`, split on `|`, strip spaces: exactly four cells, `item | status | spec | plan`.
6. `item`: lower-case letters, digits and hyphens, starting with a letter or digit, at most 64; each item once. `status`: exactly one of `waiting`, `running`, `parked`, `done`. `spec` and `plan`: not empty. Cells never hold a `|`.

Anything else is corrupt: `run_index.py` exits 1 and changes nothing; a reader treats the status as unknown.
