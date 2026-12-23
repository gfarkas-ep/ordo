#!/usr/bin/env python3
"""Audit log helper (ordo plugin, /ordo:projectrun): find, check, copy and read a run's hash-chained audit file.

    python3 -I audit.py path <run-folder>
    python3 -I audit.py verify <run-folder>
    python3 -I audit.py copy <run-folder> <item>
    python3 -I audit.py view <run-folder>
    python3 -I audit.py blocks <run-folder> [--agent <agent-id>=<item>] ... [--limit <n>]
    python3 -I audit.py session <run-folder>

The audit file is written by the ordo hook hooks/audit_hook.py only (its header has the line format); this helper
only reads it. It lies outside the project: $HOME/.claude/ordo/audit/<run folder name>-<key>.jsonl, <key> the first 16
hex digits of the SHA-256 of the run folder's physical path (keep in step with the hook). The run folder's
audit-chain.txt (committed) holds `genesis <sha256> <audit file name>`, written by start_check.py genesis, and one
`copy <item> transcripts/audit/<copy name> lines <n> last <sha256>` line per copy whose chain checked out.

path prints the audit file's path (the launch summary shows it).

verify checks the whole chain from the genesis: the file ends with a newline, every line is a JSON object, line 1 is
the genesis (prev "") and its SHA-256 is the recorded genesis hash, each later line's prev is the SHA-256 of the line
before it, and at least one line follows the genesis (the run's own verify call is one: the hook writes it before the
command runs), and each recorded copy's line <n> still has its recorded hash (so a consistent rewrite of the part
an earlier copy covered is caught; a rewrite after the last copy is not). It prints `ok: <n> lines, chained from the
genesis, last <sha256>` (exit 0) or `broken: <why>` (exit 1).

copy (an item closes, done or parked, or the run ends: <item> is the item, or `run`) copies the audit file as it
stands, under a shared lock so no hook appends meanwhile, byte for byte into the git-ignored
<run-folder>/transcripts/audit/ under its own name (a numbered suffix when taken, nothing overwritten, mode 600),
appends `<sha256>  transcripts/audit/<name>` to fingerprints.sha256 (transcript_archive.py's form and lock), then checks
the copy's chain as verify does. Intact: it appends the copy's line to audit-chain.txt and prints `copied: <path>` and
the `ok:` line (exit 0). Broken: the copy stays as evidence, no checkpoint is recorded, and it prints `copied:` and the
`broken:` line (exit 1). Refused (exit 2, nothing copied): a bad item name, a run folder whose .gitignore does not
ignore /transcripts/ (transcript_archive.py's check), a transcripts/ or transcripts/audit/ that is a symlink.

view writes <run-folder>/audit-view.txt, the committed view: the latest recorded copy, every secret_scan.py match
replaced with <REDACTED> (in each line's decoded string values, then in the raw line), after two `#` lines that name the copy and say it is redacted and not verifiable against the
chain. The unredacted copy is never committed.

blocks lists every blocked call in the audit file: a call line whose outcome line is `denied` or `not completed`
(an open call is no block yet: the hook writes `not completed` when the call's helper stops or when the run session
runs this command alone, so run it as a call of its own; a later `allowed`, `failed` or `denied` line of the same call,
from a call that was still open then, overrides that `not completed`). A `failed` call (an allowed command that exited
non-zero, a red test run) is never a block. For each, in file order:
    block: line <n>, item <item>, log <D-<k> | none>
      choice: blocked call: <tool> <denied|not completed> (rule <rule>), audit line <n>, tool_use_id <id>, agent <id> <type>
      input: <the command or path, secret-scanned and redacted, on one line, cut at 300 characters>
      args: --item <item, or run for no item> --task audit --choice "<the choice text>" --excerpt-audit <n>
<n> is the call's line in the audit file. The item: the one --agent maps the call's agent ID to; else, for a call
whose cwd lies in a worktree <root>/.claude/worktrees/<run folder name>-<item>[-<task>] of an item of the run index,
that item (the longest name that fits); else `no item` (spec Assumption 19). log names the decision log entry whose
text holds the call's tool_use_id, `none` when it is not logged yet. The args line holds, for decision_log.py append, the options that vary (ids, names and
the audit line number only, never the call's text): the run copies it as it stands and adds the fixed ones, so a block
is logged without the call's text ever on a command line (decision_log.py --excerpt-audit reads the audit line itself). Then `count: <item> <k>` per item with a block
(`no item` too), and with --limit N one `limit: <item> <k> of <N> blocks, rule <rule of its N-th block>` line per item
at or over N (never for `no item`). A `denied` call with rule `workflow-gate` (the workflow gate: ordo:workflow not
loaded yet) or `review-brief` (a reviewer dispatch with no valid `Dev-flagged items:` list) is listed as a block but
counts toward no `count:` or `limit:` line. No block: `blocks: none`. blocks
writes nothing.

session prints the run session's ID, for the transcript archive (the run cannot `echo "$CLAUDE_CODE_SESSION_ID"`: denied
under dontAsk): the `session_id` of the last call line with no agent ID, which is this call's own line, written by the
hook before the command runs (a restarted run has the earlier session's lines before it). Run it as a call of its own,
by the run session. An ID with a character other than letters, digits, `-` and `_`, or no such line: `broken: <why>`, exit 1.

Exit codes: 0 ok; 1 broken, missing or a failed write; 2 usage or refused. Standard library plus secret_scan.py,
transcript_archive.py and run_index.py (same folder); no network, no spawned processes.
"""
import fcntl
import hashlib
import json
import os
import re
import sys
import tempfile
import time

sys.dont_write_bytecode = True

FOLDER = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9][a-z0-9-]*", re.ASCII)
CHAIN = "audit-chain.txt"
GENESIS = re.compile(r"genesis ([0-9a-f]{64}) (\S+)", re.ASCII)
COPY = re.compile(r"copy ([a-z0-9][a-z0-9-]{0,63}) (transcripts/audit/[^/\s]+) lines ([0-9]+) last ([0-9a-f]{64})", re.ASCII)
ITEM = re.compile(r"[a-z0-9][a-z0-9-]{0,63}", re.ASCII)
AGENT = re.compile(r"([A-Za-z0-9_-]{1,128})=([a-z0-9][a-z0-9-]{0,63})", re.ASCII)
HERE = os.path.dirname(os.path.abspath(__file__))
VIEW = "audit-view.txt"
INPUT_MAX = 300
UNCOUNTED_RULES = {"workflow-gate", "review-brief"}  # the rules of a workflow gate or review-brief deny (hooks/audit_hook.py): listed, never counted


class Broken(Exception):
    pass


def sha(line):
    return hashlib.sha256(line).hexdigest()


def audit_path(run):
    """The audit file of the run folder (as hooks/audit_hook.py names it), or None without a usable HOME or name."""
    home = os.environ.get("HOME", "")
    name = os.path.basename(os.path.normpath(os.path.abspath(run)))
    if not os.path.isabs(home) or not FOLDER.fullmatch(name):
        return None
    key = hashlib.sha256(os.path.realpath(run).encode("utf-8")).hexdigest()[:16]
    return os.path.join(home, ".claude", "ordo", "audit", "%s-%s.jsonl" % (name, key))


def read_audit(run, shared=False):
    """The audit file's bytes (not through a symlink), or Broken; shared: under a shared lock, so no hook appends
    while it is read."""
    path = audit_path(run)
    if path is None:
        raise Broken("no audit file: no usable HOME, or the run folder has no <YYYY-MM-DD>-<slug> name")
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError as e:
        raise Broken("the audit file %s cannot be opened (%s)" % (path, e.strerror or type(e).__name__))
    with os.fdopen(fd, "rb") as f:
        if shared:
            for _ in range(100):  # about 5 s
                try:
                    fcntl.flock(f.fileno(), fcntl.LOCK_SH | fcntl.LOCK_NB)
                    break
                except OSError:
                    time.sleep(0.05)
            else:
                raise Broken("the audit file stayed locked")
        return f.read()


def record(run):
    """The lines of the run folder's audit-chain.txt (str), or Broken."""
    try:
        with open(os.path.join(run, CHAIN), encoding="utf-8") as f:
            lines = f.read().split("\n")
    except (OSError, UnicodeDecodeError) as e:
        raise Broken("%s cannot be read (%s)" % (CHAIN, type(e).__name__))
    m = GENESIS.fullmatch(lines[0])
    if not m:
        raise Broken("%s has no genesis line first" % CHAIN)
    return lines


def check_chain(data, lines, more=True):
    """(line count, last hash) when data is a whole chain matching the record lines, else Broken (naming the line).
    more: a line after the genesis is required (start_check.py genesis on a restart accepts the genesis alone)."""
    genesis = GENESIS.fullmatch(lines[0])
    if not data.endswith(b"\n"):
        raise Broken("the last line is not complete")
    rows = data[:-1].split(b"\n")
    prev = ""
    for k, row in enumerate(rows, 1):
        try:
            obj = json.loads(row)
        except ValueError:
            raise Broken("line %d: not JSON" % k)
        if not isinstance(obj, dict):
            raise Broken("line %d: not a JSON object" % k)
        if obj.get("prev") != prev:
            raise Broken("line %d: does not chain to the line before it" % k)
        if k == 1 and (obj.get("type") != "genesis" or sha(row) != genesis.group(1)):
            raise Broken("line 1: not the genesis line recorded in %s" % CHAIN)
        prev = sha(row)
    if more and len(rows) < 2:
        raise Broken("no line after the genesis: the audit hook wrote nothing in the run")
    for m in filter(None, map(COPY.fullmatch, lines[1:])):
        k = int(m.group(3))
        if not 1 <= k <= len(rows) or sha(rows[k - 1]) != m.group(4):
            raise Broken("line %d: not the line recorded at the copy for %s" % (k, m.group(1)))
    return len(rows), prev


def verify(run):
    try:
        n, last = check_chain(read_audit(run), record(run))
    except Broken as e:
        print("broken: %s" % e)
        return 1
    print("ok: %d lines, chained from the genesis, last %s" % (n, last))
    return 0


def copy(run, item):
    sys.path.insert(0, HERE)
    import transcript_archive

    if not ITEM.fullmatch(item):
        return refused("bad item name (lower case, digits, hyphens, at most 64)")
    if os.path.islink(run) or not os.path.isdir(run) or not transcript_archive.ignored(run):
        return refused("the run folder is no folder, or its .gitignore does not ignore /transcripts/")
    folder = os.path.join(run, "transcripts", "audit")
    for d in (os.path.dirname(folder), folder):
        if os.path.islink(d):
            return refused("%s is a symlink" % os.path.relpath(d, run))
    try:
        data = read_audit(run, shared=True)
        os.makedirs(folder, mode=0o700, exist_ok=True)
        fd, name = transcript_archive.reserve(folder, os.path.basename(audit_path(run)))
        try:
            view = memoryview(data)
            while view:
                view = view[os.write(fd, view):]
            os.fsync(fd)
        finally:
            os.close(fd)
        rel = "transcripts/audit/%s" % name
        try:
            transcript_archive.append_lines(run, ["%s  %s\n" % (hashlib.sha256(data).hexdigest(), rel)])
        except OSError:
            os.unlink(os.path.join(run, rel))  # no copy stays without its fingerprint
            raise
    except Broken as e:
        print("broken: %s" % e)
        return 1
    except OSError as e:
        print("audit: copy failed (%s)" % (e.strerror or type(e).__name__), file=sys.stderr)
        return 1
    print("copied: %s" % rel)
    try:
        n, last = check_chain(data, record(run))
    except Broken as e:
        print("broken: %s" % e)
        return 1
    try:
        fd = os.open(os.path.join(run, CHAIN), os.O_WRONLY | os.O_APPEND | os.O_NOFOLLOW)
        with os.fdopen(fd, "a", encoding="utf-8") as f:
            f.write("copy %s %s lines %d last %s\n" % (item, rel, n, last))
    except OSError as e:
        print("audit: copied, but %s cannot be written (%s)" % (CHAIN, e.strerror or type(e).__name__), file=sys.stderr)
        return 1
    print("ok: %d lines, chained from the genesis, last %s" % (n, last))
    return 0


def view(run):
    sys.path.insert(0, HERE)
    import secret_scan

    try:
        copies = [m for m in map(COPY.fullmatch, record(run)[1:]) if m]
        if not copies:
            raise Broken("no recorded copy yet (audit.py copy first)")
        _item, rel, n, last = copies[-1].groups()
        fd = os.open(os.path.join(run, rel), os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(fd, "rb") as f:
            data = f.read()
        body, found = redact_lines(data, secret_scan)
        head = ("# Audit view (redacted) of %s: %s lines, last chain hash %s.\n# Each secret-scan match is replaced "
                "with <REDACTED>, so this view is not verifiable against the chain; the unredacted copy stays in the "
                "git-ignored transcripts/audit/.\n" % (rel, n, last)).encode("ascii")
        tfd, tmp = tempfile.mkstemp(prefix=".audit-view-", suffix=".tmp", dir=run)
        try:
            with os.fdopen(tfd, "wb") as f:
                os.fchmod(f.fileno(), 0o644)
                f.write(head + body)
            os.replace(tmp, os.path.join(run, VIEW))
        except BaseException:
            os.unlink(tmp)
            raise
    except Broken as e:
        print("broken: %s" % e)
        return 1
    except OSError as e:
        print("audit: view not written (%s)" % (e.strerror or type(e).__name__), file=sys.stderr)
        return 1
    print("view: %s from %s, %d redaction(s)" % (VIEW, rel, found))
    return 0


def redact_lines(data, secret_scan):
    """(redacted bytes, match count): each JSON line's string values are scanned decoded (a value right before its
    closing quote, or across an escaped newline, is matched there, not in the raw JSON) and the line written again;
    then every line is scanned raw as well."""
    out, found = [], 0
    for raw in data.split(b"\n"):
        try:
            obj = json.loads(raw) if raw else None
        except ValueError:
            obj = None
        if isinstance(obj, dict):
            for k, v in obj.items():
                if isinstance(v, str):
                    b = v.encode("utf-8", "surrogatepass")
                    spans = secret_scan.find(b)
                    found += len(spans)
                    obj[k] = secret_scan.redact(b, spans).decode("utf-8", "replace")
            raw = json.dumps(obj, separators=(",", ":"), ensure_ascii=True).encode("ascii")
        spans = secret_scan.find(raw)
        found += len(spans)
        out.append(secret_scan.redact(raw, spans))
    return b"\n".join(out), found


def item_of(call, agents, items, run):
    """The item a blocked call counts for (spec Assumption 19), or `no item`."""
    aid = call.get("agent_id") or ""
    if aid in agents:
        return agents[aid]
    root = os.path.realpath(os.path.dirname(os.path.dirname(os.path.dirname(run))))
    trees = os.path.join(root, ".claude", "worktrees")
    cwd = call.get("cwd")
    real = os.path.realpath(cwd) if isinstance(cwd, str) and os.path.isabs(cwd) else ""
    if not real.startswith(trees + os.sep):
        return "no item"
    tree, name = os.path.relpath(real, trees).split(os.sep)[0], os.path.basename(run)
    fits = [i for i in items if tree == "%s-%s" % (name, i) or tree.startswith("%s-%s-" % (name, i))]
    return max(fits, key=len) if fits else "no item"


def blocks(run, agents, limit):
    sys.path.insert(0, HERE)
    import run_index
    import secret_scan

    try:
        data = read_audit(run)
    except Broken as e:
        print("broken: %s" % e)
        return 1
    try:
        items = [item for _, item, _ in run_index.parse(run_index.read_index(os.path.join(run, "index.md")))[1]]
    except Exception:
        items = []
    try:
        with open(os.path.join(run, "decisions.md"), encoding="utf-8", errors="replace") as f:
            log = re.split(r"(?m)^(?=## D-[0-9]+$)", f.read())
    except OSError:
        log = []
    calls, outcomes = [], {}
    for k, raw in enumerate(data.split(b"\n")[:data.count(b"\n")], 1):  # a last line still being written is left out
        try:
            r = json.loads(raw)
        except ValueError:
            continue
        if isinstance(r, dict) and r.get("type") == "call" and r.get("tool_use_id"):
            calls.append((k, r))
        elif isinstance(r, dict) and r.get("type") == "outcome":
            uid = r.get("tool_use_id")  # a later allowed, failed or denied is the outcome over a not completed written while
            if uid not in outcomes or outcomes[uid].get("outcome") == "not completed":  # the call was still open
                outcomes[uid] = r
    counts, nth, listed = {}, {}, False
    for k, c in calls:
        o = outcomes.get(c["tool_use_id"])
        if not o or o.get("outcome") not in ("denied", "not completed"):
            continue
        item, listed = item_of(c, agents, items, run), True
        if o.get("rule") not in UNCOUNTED_RULES:  # a workflow-gate or review-brief deny is listed, never counted: fix the cause and retry
            counts[item] = counts.get(item, 0) + 1
            if counts[item] == limit:
                nth[item] = o.get("rule") or "no allow rule or cut off"
        uid = c["tool_use_id"]
        held = re.compile(r"(?<![A-Za-z0-9_])%s(?![A-Za-z0-9_])" % re.escape(uid))  # toolu_b1 is not in toolu_b10
        entry = next((e.split("\n", 1)[0][3:] for e in log if e.startswith("## D-") and held.search(e)), "none")
        agent = "%s %s" % (c.get("agent_id"), c.get("agent_type") or "-") if c.get("agent_id") else "run session"
        given = str(c.get("input", "")).encode("utf-8", "replace")
        text = " ".join(secret_scan.redact(given, secret_scan.find(given)).decode("utf-8", "replace").split())
        choice = ("blocked call: %s %s (rule %s), audit line %d, tool_use_id %s, agent %s"
                  % (c.get("tool"), o.get("outcome"), o.get("rule") or "no allow rule or cut off", k, uid, agent))
        print("block: line %d, item %s, log %s" % (k, item, entry))
        print("  choice: %s" % choice)
        print("  input: %s" % (text if len(text) <= INPUT_MAX else text[:INPUT_MAX] + "..."))
        print('  args: --item %s --task audit --choice "%s" --excerpt-audit %d'
              % ("run" if item == "no item" else item, choice, k))
    if not listed:
        print("blocks: none")
    order = [i for i in items if i in counts] + sorted(i for i in counts if i not in items and i != "no item")
    for item in order + (["no item"] if "no item" in counts else []):
        print("count: %s %d" % (item, counts[item]))
    for item in order:
        if limit and counts[item] >= limit:
            print("limit: %s %d of %d blocks, rule %s" % (item, counts[item], limit, nth[item]))
    return 0


def session(run):
    try:
        data = read_audit(run)
    except Broken as e:
        print("broken: %s" % e)
        return 1
    found = None
    for raw in data.split(b"\n")[:data.count(b"\n")]:
        try:
            r = json.loads(raw)
        except ValueError:
            continue
        if isinstance(r, dict) and r.get("type") == "call" and not r.get("agent_id"):
            found = r.get("session_id")
    if not isinstance(found, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,128}", found):
        print("broken: no call line of the run session with a usable session ID")
        return 1
    print(found)
    return 0


def refused(why):
    print("audit: refused, %s; nothing copied" % why, file=sys.stderr)
    return 2


def main(argv):
    if len(argv) == 3 and argv[1] == "path":
        path = audit_path(argv[2])
        if path is None:
            print("audit: no usable HOME, or the run folder has no <YYYY-MM-DD>-<slug> name", file=sys.stderr)
            return 2
        print(path)
        return 0
    if len(argv) == 3 and argv[1] in ("verify", "view"):
        return (verify if argv[1] == "verify" else view)(os.path.abspath(argv[2]))
    if len(argv) == 3 and argv[1] == "session":
        return session(os.path.abspath(argv[2]))
    if len(argv) == 4 and argv[1] == "copy":
        return copy(os.path.abspath(argv[2]), argv[3])
    if len(argv) >= 3 and argv[1] == "blocks" and len(argv) % 2 == 1:
        agents, limit = {}, 0
        for opt, value in zip(argv[3::2], argv[4::2]):
            m = AGENT.fullmatch(value)
            if opt == "--agent" and m:
                agents[m.group(1)] = m.group(2)
            elif opt == "--limit" and re.fullmatch(r"[1-9][0-9]{0,5}", value):
                limit = int(value)
            else:
                break
        else:
            return blocks(os.path.abspath(argv[2]), agents, limit)
    print("audit: usage: audit.py path|verify|view|session <run-folder> | copy <run-folder> <item> | blocks <run-folder> "
          "[--agent <agent-id>=<item>] ... [--limit <n>]", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
