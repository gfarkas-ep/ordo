#!/usr/bin/env python3
"""Run files (ordo plugin, /ordo:projectrun): the run session's only way to write a root file (spec AC50).

    python3 -I run_files.py park <run-folder> <item> D-<n>
    python3 -I run_files.py write <run-folder> report.md|evals/<item>-<k>.comparison.md      (the text on stdin)
    python3 -I run_files.py roadmap-final <run-folder>

Why: the run session is a `claude --bg` session in the project root, and Claude Code refuses its Edit and Write calls
in that shared checkout. It writes through these scripts with Bash instead. Nothing here takes free text on the command
line (the run guard reads quoted text, so a command line holding a log's words can be denied): park and roadmap-final
build their text from the run folder, and write takes the text on stdin (a here-document).

park adds `- <item>: <reason> (D-<n>)` to parked.md, the reason being the Choice of decision log entry D-<n> in
decisions.md without its `parked: ` start. Refused: an item not in the index, an entry that does not exist, belongs to
another item or whose choice does not start with `parked: `. An item that already has a line in parked.md changes
nothing (a rerun after a restart). parked.md is made with its `# Parked items` heading when it is missing.

write replaces <run-folder>/report.md or an eval comparison file (evals/<item>-<k>.comparison.md, the folder made when
missing) with stdin, whole (temp file, then atomic rename). Every secret_scan.py match is replaced with <REDACTED>
first; redactions are named on stderr (class and count, never the text). No other name is accepted. An empty stdin is
refused.

roadmap-final appends to each line of the `Items:` list under `## Current goal` in <project root>/ROADMAP.md (three
folders up from the run folder) the item's final status: ` (final: done)`, ` (final: parked, D-<n>)` (the ID from
parked.md) or ` (final: not started)` (waiting and running). A status already there is replaced, so a second call
changes nothing; every other line stays byte for byte. Refused, nothing written: ROADMAP.md missing or a symlink, no
`Items:` line in the current goal, a parked item with no line in parked.md.

Exit codes: 0 written (or nothing to change); 2 refused or failed (one line on stderr, nothing written). Standard
library plus secret_scan.py, run_index.py and decision_log.py (same folder); no network, no spawned processes.
"""
import os
import re
import sys

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import decision_log  # noqa: E402  (write_new, read_log, lock)
import run_index  # noqa: E402

DID = re.compile(r"D-[1-9][0-9]*", re.ASCII)
NAME = re.compile(r"report\.md|evals/[a-z0-9][a-z0-9-]{0,63}-[0-9]+\.comparison\.md", re.ASCII)
FINAL = re.compile(r" \(final: [^)]*\)$")
PARKED = "# Parked items\n"


class Failure(Exception):
    pass


def run_folder(path):
    run = os.path.abspath(path)
    if not os.path.isfile(os.path.join(run, "index.md")):
        raise Failure("'%s' is not a run folder (no index.md)" % path)
    return run


def items(run):
    try:
        return dict((item, status) for _, item, status in run_index.parse(run_index.read_index(os.path.join(run, "index.md")))[1])
    except run_index.Corrupt as e:
        raise Failure("index.md: %s" % e)


def read(path):
    try:
        return decision_log.read_log(path).decode("utf-8", "replace")
    except decision_log.Failure as e:
        raise Failure(str(e))


def parked_line(text, item):
    """The index and the line of `item` in parked.md text, or None."""
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if line.startswith("- %s: " % item):
            return i, line
    return None


def park(run, item, did):
    if not DID.fullmatch(did):
        raise Failure("bad ID '%s' (D-<n>)" % did)
    if item not in items(run):
        raise Failure("'%s' is not an item of the index" % item)
    log = read(os.path.join(run, "decisions.md"))
    entry = next((e for e in re.split(r"(?m)^(?=## D-[0-9]+$)", log) if e.startswith("## %s\n" % did)), None)
    if entry is None:
        raise Failure("no entry %s in decisions.md" % did)
    field = dict(m.groups() for m in re.finditer(r"(?m)^- (Item|Choice): (.*)$", entry))
    if field.get("Item") != item:
        raise Failure("entry %s is not an entry of item %s" % (did, item))
    choice = field.get("Choice", "")
    if not choice.startswith("parked: ") or not choice[8:].strip():
        raise Failure("the choice of entry %s does not start with 'parked: '" % did)
    path = os.path.join(run, "parked.md")
    dirfd = os.open(run, os.O_RDONLY | os.O_DIRECTORY)
    try:
        decision_log.lock(dirfd)
        old = read(path)
        if parked_line(old, item):
            return
        base = old or PARKED
        text = base + ("" if base.endswith("\n") else "\n") + "- %s: %s (%s)\n" % (item, choice[8:].strip(), did)
        decision_log.write_new(run, "parked.md", text.encode("utf-8"))
    except OSError as e:
        raise Failure("cannot write parked.md (%s)" % decision_log.why(e))
    finally:
        os.close(dirfd)


def write(run, name):
    import secret_scan
    if not NAME.fullmatch(name):
        raise Failure("only report.md and evals/<item>-<k>.comparison.md are written")
    data = sys.stdin.buffer.read()
    if not data.strip():
        raise Failure("the text on stdin is empty")
    spans = secret_scan.find(data)
    data = secret_scan.redact(data, spans)
    folder = os.path.join(run, os.path.dirname(name))
    try:
        if os.path.islink(folder):
            raise Failure("%s is a symlink" % os.path.dirname(name))
        os.makedirs(folder, exist_ok=True)
        decision_log.write_new(folder, os.path.basename(name), data if data.endswith(b"\n") else data + b"\n")
    except OSError as e:
        raise Failure("cannot write %s (%s)" % (name, decision_log.why(e)))
    if spans:
        print("run_files: redacted %d match(es) in %s: %s" % (len(spans), name, ", ".join(sorted(set(s[2] for s in spans)))),
              file=sys.stderr)


def roadmap_final(run):
    status = items(run)
    road = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(run))), "ROADMAP.md")
    if os.path.islink(road) or not os.path.isfile(road):
        raise Failure("ROADMAP.md is missing or not a regular file")
    parked = read(os.path.join(run, "parked.md"))
    text = read(road)
    lines = text.split("\n")
    heads = [i for i, line in enumerate(lines) if line.rstrip() == "## Current goal"]
    start = next((i for i in range(heads[0] + 1, len(lines)) if lines[i].startswith("## ") or lines[i].rstrip() == "Items:"), None) \
        if heads else None
    if start is None or lines[start].rstrip() != "Items:":
        raise Failure("no 'Items:' line under '## Current goal' in ROADMAP.md")
    i = start + 1
    while i < len(lines) and lines[i].startswith("- "):
        m = re.match(r"- ([a-z0-9][a-z0-9-]{0,63}):", lines[i])
        if m and m.group(1) in status:
            item, state = m.group(1), status[m.group(1)]
            if state == "done":
                final = "done"
            elif state == "parked":
                found = parked_line(parked, item)
                d = re.search(r" \((D-[1-9][0-9]*)\)$", found[1]) if found else None
                if not d:
                    raise Failure("item %s is parked but parked.md has no line with its log ID" % item)
                final = "parked, %s" % d.group(1)
            else:
                final = "not started"
            lines[i] = FINAL.sub("", lines[i]) + " (final: %s)" % final
        i += 1
    new = "\n".join(lines)
    if new != text:
        try:
            decision_log.write_new(os.path.dirname(road), "ROADMAP.md", new.encode("utf-8"))
        except OSError as e:
            raise Failure("cannot write ROADMAP.md (%s)" % decision_log.why(e))


def main(argv):
    cmd, args = (argv[1], argv[2:]) if len(argv) > 1 else ("", [])
    if cmd == "park" and len(args) == 3:
        park(run_folder(args[0]), args[1], args[2])
    elif cmd == "write" and len(args) == 2:
        write(run_folder(args[0]), args[1])
    elif cmd == "roadmap-final" and len(args) == 1:
        roadmap_final(run_folder(args[0]))
    else:
        raise Failure("usage: run_files.py park <run-folder> <item> D-<n> | write <run-folder> <name> | "
                      "roadmap-final <run-folder>")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except (Failure, decision_log.Failure) as e:
        print("run_files: nothing written, %s" % e, file=sys.stderr)
        sys.exit(2)
    except Exception as e:  # fail closed
        print("run_files: nothing written (%s)" % type(e).__name__, file=sys.stderr)
        sys.exit(2)
