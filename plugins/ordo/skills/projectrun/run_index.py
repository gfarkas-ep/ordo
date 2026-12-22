#!/usr/bin/env python3
"""Run index (ordo plugin, /ordo:projectrun): the live item status table in a run folder's index.md.

    python3 -I run_index.py init <run-folder> <project-plan> <item> <spec> <plan> [<item> <spec> <plan> ...]
    python3 -I run_index.py set <run-folder> <item> <status>
    python3 -I run_index.py read <run-folder>

Format and folder layout: run-folder.md beside this file.

init creates the run folder skeleton (the folder must not exist or be empty; its name is <YYYY-MM-DD>-<slug>) with
every item `waiting`. set changes one item's status to waiting, running, parked or done and leaves every other byte of
index.md as it was. read prints one line `<item><TAB><status>` per table row, in table order.

Single writer: only the main session that runs the project calls init and set; dev, reviewers, qa and po never do,
and item branches never touch the run folder's index. set still takes an exclusive lock on the run folder (waiting up
to LOCK_SECONDS) and writes index.md whole (temp file in the folder, then atomic rename), so two calls cannot corrupt
it and a reader never sees half a file. read takes no lock.

Exit codes: 0 done; 1 the index cannot be read or written, its table is corrupt, or the lock stayed held (one line
on stderr, index.md untouched); 2 refused: usage, a bad status, an unknown item, bad init values or a non-empty
folder (one line on stderr, nothing written). A failed init can leave a partial folder without index.md; remove it
and run init again.

Standard library only; no network, no spawned processes.
"""
import os
import re
import sys
import tempfile
import time

sys.dont_write_bytecode = True

STATUSES = ("waiting", "running", "parked", "done")
HEADING = "## Status"
HEADER = ["item", "status", "spec", "plan"]
ITEM = re.compile(r"[a-z0-9][a-z0-9-]{0,63}", re.ASCII)
SEPARATOR = re.compile(r"\|(\s*:?-+:?\s*\|){4}", re.ASCII)
PATH = re.compile(r"[!-{}~]+", re.ASCII)  # printable ASCII, no space, no pipe
FOLDER = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9][a-z0-9-]*", re.ASCII)
LOCK_SECONDS = 10
INDEX = """# Project run %(name)s

Project plan: %(plan)s

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
%(rows)s
## ADRs

- none yet
"""


class Corrupt(Exception):
    pass


class Refused(Exception):
    pass


def cells(line):
    """The stripped cells of a table line `| a | b |`, or None when the line is not one."""
    if not (line.startswith("|") and line.endswith("|") and len(line) > 1):
        return None
    return [c.strip() for c in line[1:-1].split("|")]


def parse(text):
    """(lines, rows) for the index text; rows is a list of (line number, item, status). Corrupt on any format error."""
    lines = text.split("\n")
    heads = [i for i, line in enumerate(lines) if line.rstrip() == HEADING]
    if len(heads) != 1:
        raise Corrupt("expected one '%s' heading, found %d" % (HEADING, len(heads)))
    i = heads[0] + 1
    while i < len(lines) and not lines[i].strip():
        i += 1
    if i >= len(lines) or cells(lines[i].rstrip()) != HEADER:
        raise Corrupt("no '| item | status | spec | plan |' header under '%s'" % HEADING)
    i += 1
    if i >= len(lines) or not SEPARATOR.fullmatch(lines[i].rstrip()):
        raise Corrupt("no separator line under the table header")
    i += 1
    rows, seen = [], set()
    while i < len(lines) and lines[i].startswith("|"):
        row = cells(lines[i].rstrip())
        if row is None or len(row) != 4:
            raise Corrupt("row on line %d does not have 4 cells" % (i + 1))
        item, status, spec, plan = row
        if not ITEM.fullmatch(item):
            raise Corrupt("bad item name on line %d" % (i + 1))
        if item in seen:
            raise Corrupt("item on line %d appears twice" % (i + 1))
        if status not in STATUSES:
            raise Corrupt("bad status on line %d" % (i + 1))
        if not spec or not plan:
            raise Corrupt("empty spec or plan on line %d" % (i + 1))
        seen.add(item)
        rows.append((i, item, status))
        i += 1
    if not rows:
        raise Corrupt("the status table has no rows")
    return lines, rows


def read_index(path):
    try:
        with open(path, encoding="utf-8", newline="") as f:
            return f.read()
    except (OSError, UnicodeDecodeError) as e:
        raise Corrupt("cannot read %s (%s)" % (path, type(e).__name__))


def lock(dirfd):
    """Take an exclusive lock on the run folder, waiting up to LOCK_SECONDS; False when it stays held."""
    import fcntl
    deadline = time.monotonic() + LOCK_SECONDS
    while True:
        try:
            fcntl.flock(dirfd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return True
        except OSError:
            if time.monotonic() >= deadline:
                return False
            time.sleep(0.05)


def write_whole(folder, path, text):
    """Replace path with text: a temp file in the same folder, then an atomic rename."""
    tmpfd, tmp = tempfile.mkstemp(prefix=".index-", suffix=".tmp", dir=folder)
    try:
        with os.fdopen(tmpfd, "w", encoding="utf-8", newline="") as dst:
            dst.write(text)
        os.chmod(tmp, 0o644)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def set_status(folder, item, status):
    if status not in STATUSES:
        raise Refused("bad status (allowed: %s)" % ", ".join(STATUSES))
    path = os.path.join(folder, "index.md")
    try:
        dirfd = os.open(folder, os.O_RDONLY | os.O_DIRECTORY)
    except OSError as e:
        raise Corrupt("cannot open the run folder (%s)" % type(e).__name__)
    try:
        if not lock(dirfd):
            raise Corrupt("the run folder stayed locked for %d s; nothing written" % LOCK_SECONDS)
        text = read_index(path)
        lines, rows = parse(text)
        for i, name, _ in rows:
            if name == item:
                break
        else:
            raise Refused("no item with that name in the status table")
        spec, plan = cells(lines[i].rstrip())[2:]
        lines[i] = "| %s | %s | %s | %s |" % (item, status, spec, plan)
        try:
            write_whole(folder, path, "\n".join(lines))
        except OSError as e:
            raise Corrupt("cannot write the index (%s)" % type(e).__name__)
    finally:
        os.close(dirfd)


def init(folder, project_plan, triples):
    name = os.path.basename(os.path.normpath(folder))
    if not FOLDER.fullmatch(name):
        raise Refused("run folder name must be <YYYY-MM-DD>-<slug> (lower case, digits, hyphens)")
    if not PATH.fullmatch(project_plan):
        raise Refused("bad project plan path")
    if not triples or len(triples) % 3:
        raise Refused("expected one or more <item> <spec> <plan> triples")
    items = [triples[k:k + 3] for k in range(0, len(triples), 3)]
    if len({item for item, _, _ in items}) != len(items):
        raise Refused("an item is listed twice")
    for item, spec, plan in items:
        if not ITEM.fullmatch(item):
            raise Refused("bad item name (lower case, digits, hyphens, at most 64)")
        if not PATH.fullmatch(spec) or not PATH.fullmatch(plan):
            raise Refused("bad spec or plan path (printable, no space, no pipe)")
    if os.path.lexists(folder) and (not os.path.isdir(folder) or os.listdir(folder)):
        raise Refused("the run folder exists and is not empty")
    rows = "".join("| %s | waiting | %s | %s |\n" % tuple(t) for t in items)
    try:
        os.makedirs(folder, exist_ok=True)
        for sub in ("excerpts", "evals", "transcripts"):
            os.mkdir(os.path.join(folder, sub))
        for fname, text in ((".gitignore", "/transcripts/\n"), ("decisions.md", "# Decision log\n"),
                            ("parked.md", "# Parked items\n"), ("fingerprints.sha256", ""),
                            ("index.md", INDEX % {"name": name, "plan": project_plan, "rows": rows})):
            with open(os.path.join(folder, fname), "x", encoding="utf-8", newline="") as f:
                f.write(text)
    except OSError as e:
        raise Corrupt("cannot create the run folder (%s)" % type(e).__name__)


def main(argv):
    if len(argv) == 3 and argv[1] == "read":
        try:
            _, rows = parse(read_index(os.path.join(argv[2], "index.md")))
        except Corrupt as e:
            print("run_index: %s" % e, file=sys.stderr)
            return 1
        for _, item, status in rows:
            print("%s\t%s" % (item, status))
        return 0
    if len(argv) == 5 and argv[1] == "set":
        try:
            set_status(argv[2], argv[3], argv[4])
        except Refused as e:
            print("run_index: refused, %s; nothing written" % e, file=sys.stderr)
            return 2
        except Corrupt as e:
            print("run_index: %s; nothing written" % e, file=sys.stderr)
            return 1
        return 0
    if len(argv) >= 4 and argv[1] == "init":
        try:
            init(argv[2], argv[3], argv[4:])
        except Refused as e:
            print("run_index: refused, %s; nothing written" % e, file=sys.stderr)
            return 2
        except Corrupt as e:
            print("run_index: %s" % e, file=sys.stderr)
            return 1
        return 0
    print("run_index: usage: run_index.py init <run-folder> <project-plan> <item> <spec> <plan> [...]"
          " | read <run-folder> | set <run-folder> <item> <status>", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
