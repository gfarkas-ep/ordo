#!/usr/bin/env python3
"""SessionStart hook (ordo plugin): report each invalid value-setting line it can check.

Reads the project CLAUDE.md (the project dir is the hook JSON's "cwd", else the process cwd, as in
goal_context.py) and $HOME/.claude/CLAUDE.md with the value-settings rule (shared/value-settings.md): a line
counts only when the whole line, stripped, is `ordo <key>: <value>` with one space and no space in the value;
the project file beats the global one; in one file the last valid line wins. A stripped line that starts with
`ordo <key>:` for a key below but is not valid is invalid. For each invalid line, in file order (project file
first), one line:

  ordo: ignored "<line>" in the project CLAUDE.md|global CLAUDE.md; using <value> (<level>)

where <value> and <level> (project, global or default) are what the key resolves to. Then, when a stripped line of
either file starts with `ordo <key>:` for a key in REMOVED (any value, valid or not), one more line names each such
key once per level, project first:

  ordo: removed settings, delete these lines: <key> (<level>), ...

A removed key is never reported as ignored. All lines go out as one
JSON object: {"systemMessage": <lines>, "hookSpecificOutput": {"hookEventName": "SessionStart",
"additionalContext": <lines>}}. No invalid line and no removed key: nothing is printed.

Checked keys: the positive-integer keys, addon_scope, project_type (project file only: a
global line is ignored and never reported) and domain_skills (a list: comma-separated names, space allowed
after the colon and around a comma; an empty list, an empty name or a name with a space is invalid, as in
usage-report.py's setting_value). Free-text keys (project_type_goal and any other) are never reported. A file
that is missing, unreadable, not UTF-8, over 1 MB or not a regular file is silent. Always exits 0 and never
writes to stderr: any error prints nothing.

Standard library only; no file writes, no network, no subprocess.
"""
import json
import os
import re
import stat
import sys

MAX_FILE = 1 << 20
POSITIVE = re.compile(r"[0-9]{1,18}")
# key -> (valid(value) -> bool, default shown when no level has a valid line)
KEYS = {key: (lambda v: bool(POSITIVE.fullmatch(v)) and int(v) > 0, default) for key, default in (
    ("watch_check_minutes", "5"), ("long_run_seconds", "60"),
    ("max_parallel", "3"), ("max_parallel_tests", str(os.cpu_count() or 1)),
    ("reader_threshold_tokens", "200000"), ("reader_threshold_files", "10"),
    ("reader_cap_tokens", "80000"), ("reader_cap_files", "10"), ("addon_max_lines", "40"),
    ("spike_minutes", "30"))}
KEYS["addon_scope"] = (lambda v: v in ("global", "project", "ask"), "global")
KEYS["project_type"] = (lambda v: v in ("long_lived", "prototype"), "none")
KEYS["domain_skills"] = (lambda v: all(re.fullmatch(r"[^\s,]+", n.strip()) for n in v.split(",")), "none")
PROJECT_ONLY = ("project_type",)
LIST_KEYS = ("domain_skills",)  # the value is the rest of the line, not one word
REMOVED = ("watch_report_minutes", "watch_check_by")  # removed in 0.30.0: named at session start, never checked


def project_dir():
    try:
        data = json.loads(sys.stdin.read())
        if isinstance(data, dict) and isinstance(data.get("cwd"), str) and data["cwd"]:
            return data["cwd"]
    except Exception:
        pass
    return os.getcwd()


def read_lines(path):
    """The stripped lines of a regular, UTF-8 file of at most 1 MB, else [] (read like guard_bash.switch_value)."""
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)  # O_NONBLOCK: a FIFO does not hang the open
        try:
            if not stat.S_ISREG(os.fstat(fd).st_mode):
                return []
            with os.fdopen(fd, "rb", closefd=False) as f:
                data = f.read(MAX_FILE + 1)
        finally:
            os.close(fd)
        if len(data) > MAX_FILE:
            return []
        return [line.strip() for line in data.decode("utf-8-sig").split("\n")]
    except (OSError, UnicodeDecodeError):
        return []


def scan(lines, keys):
    """(last valid value per key, [(key, invalid line)] in file order)."""
    valid, invalid = {}, []
    for line in lines:
        for key in keys:
            if not line.startswith("ordo %s:" % key):
                continue
            m = re.fullmatch((r"ordo %s:\s+(.*)" if key in LIST_KEYS else r"ordo %s: (\S+)") % re.escape(key), line)
            if m and KEYS[key][0](m.group(1)):
                v = m.group(1)
                valid[key] = str(int(v)) if POSITIVE.fullmatch(v) and key not in LIST_KEYS else v
            else:
                invalid.append((key, line))
    return valid, invalid


def notices(proj):
    levels = [("project", os.path.join(proj, "CLAUDE.md"))]
    home = os.environ.get("HOME", "")
    if home and os.path.isabs(home):
        levels.append(("global", os.path.join(home, ".claude", "CLAUDE.md")))
    scanned, removed = [], []
    for level, path in levels:
        lines = read_lines(path)
        keys = [k for k in KEYS if level == "project" or k not in PROJECT_ONLY]
        scanned.append((level,) + scan(lines, keys))
        removed += ["%s (%s)" % (k, level) for k in REMOVED if any(ln.startswith("ordo %s:" % k) for ln in lines)]
    out = []
    for level, _, invalid in scanned:
        for key, line in invalid:
            value, where = KEYS[key][1], "default"
            for lv, valid, _ in scanned:
                if key in valid:
                    value, where = valid[key], lv
                    break
            out.append('ordo: ignored "%s" in the %s CLAUDE.md; using %s (%s)' % (line, level, value, where))
    if removed:
        out.append("ordo: removed settings, delete these lines: " + ", ".join(removed))
    return out


def main():
    lines = notices(project_dir())
    if lines:
        text = "\n".join(lines)
        sys.stdout.write(json.dumps({"systemMessage": text, "hookSpecificOutput": {
            "hookEventName": "SessionStart", "additionalContext": text}}) + "\n")


if __name__ == "__main__":
    try:
        main()
    except BaseException:  # fail open and silent: a settings hook bug must never disturb a session
        pass
    sys.exit(0)
