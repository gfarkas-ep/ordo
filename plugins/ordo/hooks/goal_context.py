#!/usr/bin/env python3
"""SessionStart hook (ordo plugin): print the workflow line, then the `## Current goal` section of ROADMAP.md.

The workflow line (one line telling the session to load the ordo:workflow skill) is written
and flushed first, before ROADMAP.md is read, so no ROADMAP.md problem can suppress it.

Reads the hook JSON on stdin; the project dir is its "cwd" when that is a string,
else the process cwd. The goal is the first line equal to `## Current goal`
(CRLF normalised, trailing spaces ignored); its section runs to the next line
starting with `## ` or EOF, minus leading and trailing blank lines. Output is a
one-line header plus the section, capped at 15 lines and 1200 bytes (whole lines);
a cut ends with `…(truncated, see ROADMAP.md)`.

Project run (/ordo:projectrun): when the section has a line starting `Run: <run folder>` and a line `Items:`,
each `- ` line right under `Items:` gets `: <status>` appended, from the row of `<run folder>/index.md` whose
spec path the line names as a whole word (status table format: skills/projectrun/run-folder.md; parsed here
with run_index.py's rules, not imported). A line with no matching row keeps no status. When the index is
missing, unreadable, corrupt, or resolves outside the project (a `..` part, an absolute path or symlink
leading out), the static list is printed as written. When the section would pass the cap, the item list is
shortened to the most items that fit, followed by `…(<n> more items, see <run folder>/index.md)` (`see
ROADMAP.md` when the index was not read); when not even that fits, the usual cut applies. Without both
lines the output is exactly as described above.

Prints only the workflow line when there is no ROADMAP.md, it is unreadable or not UTF-8,
there is no section or it is empty. Always exits 0, never writes to stderr.

Right after the workflow line (and before the goal block, even without a goal) it prints one
line `ordo: switched off: <key> (<where>), ...` naming each of the 14 switch keys that is off
at its winning level, in README order; <where> is `project CLAUDE.md` or `~/.claude/CLAUDE.md`.
The project dir's CLAUDE.md beats $HOME/.claude/CLAUDE.md; no value at either level means on.
The lines are read with switch_value() imported from guard_bash.py in this directory, so the
guard and the hook share one rule. The import and the read happen after the workflow line is
flushed and any failure prints no switch line. Nothing extra is printed when no key is off.

Standard library only; no file writes, no network, no subprocess.
"""
import json
import os
import re
import sys

WORKFLOW_LINE = "ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills)."
HEADER = "ordo: current goal (from ROADMAP.md). Load the ordo:goal skill before your next reply."
TRUNCATED = "…(truncated, see ROADMAP.md)"
SWITCH_KEYS = ("guard_hook", "git_rules", "eval_budget", "dev_helper_tier1", "dev_helper_tier2",
               "code_review_tier1", "code_review_tier2", "plan_review", "qa_check",
               "po_acceptance_tier1", "po_acceptance_tier2", "stall_watch", "spike", "workflow_gate")
MAX_LINES = 15
MAX_BYTES = 1200
# run index status table: the same rules as skills/projectrun/run_index.py parse() (format: run-folder.md)
RUN_HEADING = "## Status"
RUN_HEADER = ["item", "status", "spec", "plan"]
RUN_STATUSES = ("waiting", "running", "parked", "done")
RUN_ITEM = re.compile(r"[a-z0-9][a-z0-9-]{0,63}", re.ASCII)
RUN_SEPARATOR = re.compile(r"\|(\s*:?-+:?\s*\|){4}", re.ASCII)


def project_dir():
    try:
        data = json.loads(sys.stdin.read())
        if isinstance(data, dict) and isinstance(data.get("cwd"), str) and data["cwd"]:
            return data["cwd"]
    except Exception:
        pass
    return os.getcwd()


def goal_section(text):
    lines = text.replace("\r\n", "\n").split("\n")
    start = next((i for i, ln in enumerate(lines) if ln.rstrip(" ") == "## Current goal"), None)
    if start is None:
        return []
    section = []
    for line in lines[start + 1:]:
        if line.startswith("## "):
            break
        section.append(line)
    while section and not section[0].strip():
        section.pop(0)
    while section and not section[-1].strip():
        section.pop()
    return section


def table_cells(line):
    """The stripped cells of a table line `| a | b |`, or None when the line is not one."""
    if not (line.startswith("|") and line.endswith("|") and len(line) > 1):
        return None
    return [c.strip() for c in line[1:-1].split("|")]


def index_rows(text):
    """[(spec, status)] of the run index status table, or None when the table is corrupt (run_index.py's rules)."""
    lines = text.split("\n")
    heads = [i for i, line in enumerate(lines) if line.rstrip() == RUN_HEADING]
    if len(heads) != 1:
        return None
    i = heads[0] + 1
    while i < len(lines) and not lines[i].strip():
        i += 1
    if i >= len(lines) or table_cells(lines[i].rstrip()) != RUN_HEADER:
        return None
    i += 1
    if i >= len(lines) or not RUN_SEPARATOR.fullmatch(lines[i].rstrip()):
        return None
    i += 1
    rows, seen = [], set()
    while i < len(lines) and lines[i].startswith("|"):
        row = table_cells(lines[i].rstrip())
        if row is None or len(row) != 4:
            return None
        item, status, spec, plan = row
        if not RUN_ITEM.fullmatch(item) or item in seen or status not in RUN_STATUSES or not spec or not plan:
            return None
        seen.add(item)
        rows.append((spec, status))
        i += 1
    return rows or None


def read_run_index(proj, run):
    """The status rows of the run index the `Run:` value names, or None when it cannot be read or is corrupt.

    The index must stay inside the project: a `..` part, or a path (absolute or through a symlink) that
    resolves outside the project, counts as unreadable.
    """
    try:
        if ".." in run.replace("\\", "/").split("/"):
            return None
        base = os.path.realpath(proj)
        path = os.path.realpath(os.path.join(proj, run, "index.md"))
        if os.path.commonpath([base, path]) != base or not os.path.isfile(path):
            return None
        with open(path, "rb") as f:
            return index_rows(f.read().decode("utf-8"))
    except Exception:
        return None


def names_path(line, path):
    """True when path appears in line as a whole word (bounded by start, end, space or `(),;:` and backticks)."""
    return re.search(r"(?<![^\s(`])" + re.escape(path) + r"(?![^\s),;:`])", line) is not None


def fits(lines):
    """True when main() prints lines whole: at most MAX_LINES lines and MAX_BYTES bytes (newlines counted)."""
    return len(lines) <= MAX_LINES and sum(len(ln.encode("utf-8")) + 1 for ln in lines) <= MAX_BYTES


def with_run_status(proj, section):
    """The section with live item status when it holds a `Run:` line and an `Items:` list; else section unchanged."""
    run = next((ln[len("Run: "):].strip() for ln in section if ln.startswith("Run: ")), None)
    start = next((i for i, ln in enumerate(section) if ln.rstrip() == "Items:"), None)
    if run is None or start is None:
        return section
    end = start + 1
    while end < len(section) and section[end].startswith("- "):
        end += 1
    rows = read_run_index(proj, run)
    out = list(section)
    if rows is not None:
        for k in range(start + 1, end):
            status = next((s for spec, s in rows if names_path(section[k], spec)), None)
            if status:
                out[k] = section[k].rstrip() + ": " + status
    if fits(out):
        return out
    where = os.path.join(run, "index.md") if rows is not None else "ROADMAP.md"
    items = end - start - 1
    for keep in range(items - 1, -1, -1):
        more = items - keep
        short = out[:start + 1 + keep] + ["…(%d more item%s, see %s)" % (more, "s" if more > 1 else "", where)] + out[end:]
        if fits(short):
            return short
    return out  # even no item fits: main() cuts it as it cuts any section


def switched_off_line(proj):
    """The `ordo: switched off: ...` line, or "" when no key is off or anything goes wrong."""
    try:
        sys.dont_write_bytecode = True  # importing guard_bash must not write a .pyc
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from guard_bash import switch_value
        levels = [(os.path.join(proj, "CLAUDE.md"), "project CLAUDE.md")]
        home = os.environ.get("HOME", "")
        if home:
            levels.append((os.path.join(home, ".claude", "CLAUDE.md"), "~/.claude/CLAUDE.md"))
        off = []
        for key in SWITCH_KEYS:
            for path, where in levels:
                value = switch_value(path, key)
                if value:
                    if value == "off":
                        off.append("%s (%s)" % (key, where))
                    break
        return "ordo: switched off: " + ", ".join(off) if off else ""
    except Exception:
        return ""


def main():
    sys.stdout.write(WORKFLOW_LINE + "\n")
    sys.stdout.flush()
    proj = project_dir()
    line = switched_off_line(proj)
    if line:
        sys.stdout.write(line + "\n")
        sys.stdout.flush()
    with open(os.path.join(proj, "ROADMAP.md"), "rb") as f:
        text = f.read().decode("utf-8")
    section = goal_section(text)
    if not section:
        return
    section = with_run_status(proj, section)
    kept, size = [], 0
    for line in section:
        size += len(line.encode("utf-8")) + 1
        if len(kept) >= MAX_LINES or size > MAX_BYTES:
            kept.append(TRUNCATED)
            break
        kept.append(line)
    sys.stdout.write("\n".join([HEADER] + kept) + "\n")


if __name__ == "__main__":
    try:
        main()
    except BaseException:  # fail open and silent: a goal hook bug must never disturb a session
        pass
    sys.exit(0)
