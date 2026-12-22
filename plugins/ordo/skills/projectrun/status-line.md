# Status line change for the 7-day usage reading

`/ordo:projectrun` needs the 7-day usage figure before it starts a run (spec AC5). Claude Code hands it to the status line command only, as `rate_limits.seven_day` in the JSON on the command's stdin (Pro and Max plans, after the first response of a session). `usage_capture.py` in this folder saves that figure to `~/.config/ordo/rate-limits.json`; `usage_capture.py read` gives it back to the run.

ordo never makes this change itself. The skill shows the line and applies it only after the user's yes.

## The one-line change

The status line is the `statusLine` entry in the user's Claude Code settings:

```json
"statusLine": { "type": "command", "command": "<their command>" }
```

Put the capture in front of their command with a pipe. `--tee` copies the JSON to stdout unchanged, so their command gets the same input as before and its output is what shows:

```
python3 -I <plugin folder>/skills/projectrun/usage_capture.py --tee | <their command>
```

With no status line of their own, the command is the capture alone (it prints nothing, so the status line stays empty):

```
python3 -I <plugin folder>/skills/projectrun/usage_capture.py
```

`<plugin folder>` is the absolute path of the plugin in the marketplace's own copy, `~/.claude/plugins/marketplaces/<marketplace>/plugins/ordo` written out in full (`<marketplace>` is `ordo-marketplace` for the published plugin). That path holds no version number, so it stays the same across plugin updates. Use it only when `usage_capture.py` exists there.

When it does not (for example a marketplace added from a local folder), the fallback is the installed copy the skill runs from, `~/.claude/plugins/cache/<marketplace>/ordo/<version>/`. It holds the version number, so after a plugin update the line still points at the older copy until it is changed again, and that copy can disappear when an update or cleanup removes old versions. Then `python3` cannot open the script: their command gets no input, so the status line shows whatever their command prints with empty input (often nothing), and no reading is saved, so 30 minutes later a run refuses to start for want of a reading. The fix is to point the line at the current plugin folder; the skill says so when it shows a fallback line.

## What it does and does not do

- Capture always exits 0 and writes nothing to stderr; on input without a 7-day figure, malformed input or any failure it writes nothing and keeps the earlier reading. `--tee` passes the input through first, whatever it holds.
- The file is written atomically, mode 600, in a folder created mode 700; a symlinked folder or file is not followed.
- `read` prints the percentage and exits 0. It exits non-zero, printing nothing on stdout, when the file is missing, is a symlink, is not a regular file (a folder or a FIFO, refused without waiting), is malformed (not JSON, a field missing or of the wrong type), is dated in the future, or is 30 minutes old or older (`--max-age-minutes N` sets another limit; a reading exactly N minutes old is stale). The run treats each of these as no reading.
- The 5-hour figure is not saved; it has no effect on a run.

To undo: put the `command` back to `<their command>`, and delete `~/.config/ordo/rate-limits.json` if wanted.
