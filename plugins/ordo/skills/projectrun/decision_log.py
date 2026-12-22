#!/usr/bin/env python3
"""Decision log (ordo plugin, /ordo:projectrun): append one entry to a run folder's decisions.md, or add a landed
commit's hash to an existing entry.

    python3 -I decision_log.py append <run-folder> --item I --task T --plan-line L --choice C --asked A
                                      [--pointer P ...] --excerpt FILE|-
    python3 -I decision_log.py append <run-folder> ... --excerpt-audit <audit-line-number>
    python3 -I decision_log.py add-commit <run-folder> D-<n> <hash>

The entry gets the next ID D-<n> of this run's log (1 + the highest ID in decisions.md or in excerpts/; each run
starts at D-1, there is no counter across runs). The quoted context (FILE, or stdin for `-`) is copied word for
word into excerpts/D-<n>.md. For a blocked call the run never types the call's text (the run guard reads quoted
text, so logging a block would block again): --excerpt-audit <n> (instead of --excerpt) makes the script read line
<n> of the run's audit file itself (the file audit.py path names, found from the run folder), take that call's tool
and input (the command or path), redact the input with secret_scan.py, flatten it to one line, cut it at 1000
characters and write that as the excerpt. A line that is not a call line, a missing line or an unreadable audit
file is a failure (exit 2, nothing written; the run treats it as an audit failure, spec AC44). Entry format, appended to decisions.md (created with a `# Decision log` heading):

    ## D-<n>

    - Time: <UTC, YYYY-MM-DDTHH:MM:SSZ>
    - Item: I
    - Task: T
    - Plan line: L
    - Choice: C
    - Normal flow would have asked: A
    - Context: [excerpts/D-<n>.md](excerpts/D-<n>.md)
    - Pointers: P1; P2   (or `none`)

Field values are flattened to one line (a newline cannot forge a heading). Both the entry and the excerpt go
through secret_scan.py (same folder) and every match is replaced with <REDACTED> before anything is written.
On success stdout is exactly one line, the commit trailer `Decision: D-<n>`; redactions are named on stderr
(class and count, never the text).

The run folder must exist; only decisions.md and excerpts/ are created in it. An exclusive lock on the run folder
(waits up to about 10 s) keeps two concurrent appends from taking the same ID. The excerpt is written first, then decisions.md is rewritten whole (temp file, then atomic rename); when the log write
fails the excerpt is removed again, so a failure leaves no half entry.

add-commit records that a commit carrying the trailer `Decision: D-<n>` has landed (the entry is written before the
commit that names it, so the hash comes after). It adds the line `- Commits: <hash>` to entry D-<n>, right after its
last field line, or appends `; <hash>` to that line when it is there; nothing else changes and stdout stays empty.
A hash the entry already names (a rerun after a restart) changes nothing, exits 0 and says so on stdout.
The hash is the full lower-case commit hash (40 hex characters, or 64 in a SHA-256 repository). Refused: a bad ID
or hash, an ID with no `## D-<n>` heading in decisions.md. Same lock and whole-file
atomic write as append.

Exit codes: 0 written; 2 refused or failed (bad usage, an empty field, missing run folder, unreadable excerpt or
log, the scanner cannot be loaded, lock not taken, any write failure, any crash). Every non-zero exit means nothing
was written; the run must stop and not go on without its log.

Standard library plus secret_scan.py; no network, no spawned processes.
"""
import argparse
import json
import os
import re
import stat
import sys
import tempfile
import time

sys.dont_write_bytecode = True  # importing secret_scan must not write a .pyc

HERE = os.path.dirname(os.path.abspath(__file__))
HEADING = re.compile(rb"^## D-([0-9]+)$", re.M)
EXCERPT = re.compile(r"D-([0-9]+)\.md")
DID = re.compile(r"D-[1-9][0-9]*", re.ASCII)
HASH = re.compile(r"[0-9a-f]{40}|[0-9a-f]{64}", re.ASCII)
COMMITS = b"- Commits: "
AUDIT_INPUT_MAX = 1000
LOCK_TRIES = 200  # 200 x 0.05 s


class Failure(Exception):
    pass


def why(e):
    return getattr(e, "strerror", None) or type(e).__name__


def flat(value, name):
    v = " ".join(value.split())
    if not v:
        raise Failure("--%s is empty" % name)
    return v


def read_excerpt(path):
    try:
        if path == "-":
            return sys.stdin.buffer.read()
        with open(path, "rb") as f:
            return f.read()
    except OSError as e:
        raise Failure("cannot read the excerpt (%s)" % why(e))


def audit_excerpt(run, number, secret_scan):
    """The excerpt bytes for audit line `number` of the run's audit file: the call's tool and its redacted, cut input."""
    import audit  # the one place that knows where the audit file lies and how to read it
    if not re.fullmatch(r"[1-9][0-9]{0,8}", number):
        raise Failure("bad audit line number '%s'" % number)
    try:
        data = audit.read_audit(run, shared=True)
    except audit.Broken as e:
        raise Failure("cannot read the audit line (%s)" % e)
    except OSError as e:
        raise Failure("cannot read the audit file (%s)" % why(e))
    rows = data.split(b"\n")[:data.count(b"\n")]  # a last line still being written is left out
    n = int(number)
    if n > len(rows):
        raise Failure("the audit file has no line %d" % n)
    try:
        call = json.loads(rows[n - 1])
    except ValueError:
        call = None
    if not isinstance(call, dict) or call.get("type") != "call" or not isinstance(call.get("tool"), str):
        raise Failure("audit line %d is not a call line" % n)
    given = str(call.get("input", "")).encode("utf-8", "replace")
    text = " ".join(secret_scan.redact(given, secret_scan.find(given)).decode("utf-8", "replace").split())
    if len(text) > AUDIT_INPUT_MAX:
        text = text[:AUDIT_INPUT_MAX] + "..."
    return ("%s\n%s\n" % (" ".join(call["tool"].split()), text)).encode("utf-8")


def read_log(path):
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return b""
    except OSError as e:
        raise Failure("cannot open decisions.md (%s)" % why(e))
    try:
        with os.fdopen(fd, "rb") as f:
            if not stat.S_ISREG(os.fstat(f.fileno()).st_mode):
                raise Failure("decisions.md is not a regular file")
            return f.read()
    except OSError as e:
        raise Failure("cannot read decisions.md (%s)" % why(e))


def lock(dirfd):
    import fcntl
    for _ in range(LOCK_TRIES):
        try:
            fcntl.flock(dirfd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return
        except OSError:
            time.sleep(0.05)
    raise Failure("the run folder is locked by another append")


def write_new(folder, name, data):
    """Write data to folder/name whole: temp file in the same folder, then atomic rename."""
    fd, tmp = tempfile.mkstemp(prefix=".decision-log-", suffix=".tmp", dir=folder)
    try:
        with os.fdopen(fd, "wb") as f:
            os.fchmod(f.fileno(), 0o644)
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, os.path.join(folder, name))
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def append(args):
    sys.path.insert(0, HERE)
    import secret_scan  # one copy of the patterns; a failed import fails the append

    fields = [("Item", flat(args.item, "item")), ("Task", flat(args.task, "task")),
              ("Plan line", flat(args.plan_line, "plan-line")), ("Choice", flat(args.choice, "choice")),
              ("Normal flow would have asked", flat(args.asked, "asked"))]
    pointers = [flat(p, "pointer") for p in args.pointer or []]
    run = os.path.abspath(args.run)
    excerpt = audit_excerpt(run, args.excerpt_audit, secret_scan) if args.excerpt_audit else read_excerpt(args.excerpt)
    if not excerpt.strip():
        raise Failure("the excerpt is empty")

    if not os.path.isdir(run):
        raise Failure("run folder '%s' does not exist" % args.run)
    dirfd = os.open(run, os.O_RDONLY | os.O_DIRECTORY)
    try:
        lock(dirfd)
        log_path = os.path.join(run, "decisions.md")
        exc_dir = os.path.join(run, "excerpts")
        old = read_log(log_path)
        used = [int(m) for m in HEADING.findall(old)]
        if os.path.isdir(exc_dir):
            used += [int(m.group(1)) for m in map(EXCERPT.fullmatch, os.listdir(exc_dir)) if m]
        did = "D-%d" % (max(used, default=0) + 1)

        stamp = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        lines = ["## %s" % did, "", "- Time: %s" % stamp]
        lines += ["- %s: %s" % kv for kv in fields]
        lines += ["- Context: [excerpts/%s.md](excerpts/%s.md)" % (did, did),
                  "- Pointers: %s" % ("; ".join(pointers) or "none"), ""]
        entry = "\n".join(lines).encode("utf-8")
        excerpt = ("# %s context\n\n" % did).encode("utf-8") + excerpt
        if not excerpt.endswith(b"\n"):
            excerpt += b"\n"

        found = []
        spans = secret_scan.find(entry)
        found += [s[2] for s in spans]
        entry = secret_scan.redact(entry, spans)
        spans = secret_scan.find(excerpt)
        found += [s[2] for s in spans]
        excerpt = secret_scan.redact(excerpt, spans)

        if old:
            body = old + (b"" if old.endswith(b"\n") else b"\n") + b"\n" + entry
        else:
            body = b"# Decision log\n\n" + entry

        try:
            os.makedirs(exc_dir, exist_ok=True)
            write_new(exc_dir, did + ".md", excerpt)
        except OSError as e:
            raise Failure("cannot write the excerpt (%s)" % why(e))
        try:
            write_new(run, "decisions.md", body)
        except BaseException as e:
            try:
                os.unlink(os.path.join(exc_dir, did + ".md"))
            except OSError:
                pass
            raise Failure("cannot write decisions.md (%s)" % why(e))
    finally:
        os.close(dirfd)
    if found:
        print("decision_log: redacted %d match(es) in %s: %s" % (len(found), did, ", ".join(sorted(set(found)))),
              file=sys.stderr)
    print("Decision: %s" % did)


def add_commit(args):
    if not DID.fullmatch(args.id):
        raise Failure("bad ID '%s' (D-<n>)" % args.id)
    if not HASH.fullmatch(args.hash):
        raise Failure("bad commit hash (the full lower-case hash, 40 or 64 hex characters)")
    run = os.path.abspath(args.run)
    if not os.path.isdir(run):
        raise Failure("run folder '%s' does not exist" % args.run)
    dirfd = os.open(run, os.O_RDONLY | os.O_DIRECTORY)
    try:
        lock(dirfd)
        lines = read_log(os.path.join(run, "decisions.md")).split(b"\n")
        heading = ("## " + args.id).encode()
        if heading not in lines:
            raise Failure("no entry %s in decisions.md" % args.id)
        start = lines.index(heading)
        end = next((i for i in range(start + 1, len(lines)) if HEADING.fullmatch(lines[i])), len(lines))
        h = args.hash.encode()
        found = [i for i in range(start, end) if lines[i].startswith(COMMITS)]
        if found:
            i = found[0]
            if h in lines[i][len(COMMITS):].split(b"; "):
                print("decision_log: %s already names %s; nothing changed" % (args.id, args.hash))
                return
            lines[i] += b"; " + h
        else:
            last = max(i for i in range(start, end) if lines[i].startswith(b"- ") or i == start)
            lines.insert(last + 1, COMMITS + h)
        try:
            write_new(run, "decisions.md", b"\n".join(lines))
        except OSError as e:
            raise Failure("cannot write decisions.md (%s)" % why(e))
    finally:
        os.close(dirfd)


def main(argv):
    p = argparse.ArgumentParser(prog="decision_log.py")
    sub = p.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("append")
    a.add_argument("run")
    for name in ("item", "task", "plan-line", "choice", "asked"):
        a.add_argument("--" + name, required=True)
    src = a.add_mutually_exclusive_group(required=True)
    src.add_argument("--excerpt")
    src.add_argument("--excerpt-audit")
    a.add_argument("--pointer", action="append")
    c = sub.add_parser("add-commit")
    for name in ("run", "id", "hash"):
        c.add_argument(name)
    args = p.parse_args(argv[1:])
    (append if args.cmd == "append" else add_commit)(args)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except Failure as e:
        print("decision_log: not written, %s" % e, file=sys.stderr)
        sys.exit(2)
    except Exception as e:  # fail closed: no entry, non-zero
        print("decision_log: not written (%s)" % type(e).__name__, file=sys.stderr)
        sys.exit(2)
