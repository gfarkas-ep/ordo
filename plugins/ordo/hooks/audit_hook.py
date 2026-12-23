#!/usr/bin/env python3
"""Audit log hook (ordo plugin, /ordo:projectrun): in a project run, append one hash-chained JSON line per tool call,
call outcome and helper start or stop to the run's audit file, outside the project. The model never writes it.

Acts only when ORDO_PROJECTRUN is set and not empty (the run marker: the launch sets it to the run folder, an absolute
path, for the run session and its helpers). Without it the hook reads nothing, writes nothing, prints nothing and
exits 0 at once; hooks.json guards its command at shell level (`[ -z "$ORDO_PROJECTRUN" ] || python3 ...`), so no
python even starts outside a run.

Audit file: $HOME/.claude/ordo/audit/<run folder name>-<key>.jsonl, <key> the first 16 hex digits of the SHA-256 of
the run folder's physical path (UTF-8); skills/projectrun/audit.py path computes the same name (keep the two in step).
The folder is made mode 700 and the file mode 600; neither is followed through a symlink. Only the genesis creates
the file: start_check.py genesis runs this hook with hook_event_name ProjectRunGenesis, and the hook makes the file
(never over an existing one) with the genesis line. Every other event appends and never creates it.

Lines: one JSON object each (compact, ASCII). `prev` is the SHA-256 hex of the previous line's full text, without its
newline; the genesis line has prev "".
  genesis  {"type":"genesis","time","run","prev"}: run is the marker.
  call     PreToolUse, every tool: {"type":"call","time","session_id","agent_id","agent_type","tool","input",
           "tool_use_id","cwd","prev"}. agent_id and agent_type are "" for the run session. input is the command
           (Bash, Monitor), the file or notebook path, the url, the query or the skill; else the helper type and
           description (Agent), the pattern and path (Glob, Grep); else "". Edit and Write contents are not written.
  outcome  {"type":"outcome","time","tool_use_id","outcome","guard","rule","prev"}, outcome one of:
           allowed        at the call's PostToolUse; guard and rule "".
           failed         at the call's PostToolUseFailure (an allowed command that exits non-zero, a red test run);
                          guard and rule "", and "error": the payload's error text, cut to 200 characters, a word the
                          cut splits dropped whole (no secret fragment the view's scan would miss). Never a block.
           denied         right after the call line, when the guard's run mode denies the call: a Bash command, or
                          an Edit, Write or NotebookEdit of a protected path (spec AC48); guard "guard_bash", rule its
                          family. The hook asks guard_bash.run_family() or run_edit_family(), the functions the guard
                          itself runs, so both decisions are one; and it denies the call too, with the guard's reason,
                          so no `denied` line stands for a call that ran. When the guard denies nothing, a call
                          the workflow gate denies (workflow_gate.gate_decision(), the function the gate runs: the
                          run session's Edit, Write or `git commit` before ordo:workflow is loaded) gets guard
                          "workflow_gate", rule "workflow-gate", and is denied here too with the gate's reason; so is
                          an Agent call for ordo:code-reviewer that the review-brief check denies
                          (workflow_gate.review_decision(), the function its hook runs: no valid
                          `Dev-flagged items:` list in the brief) when nothing else denied it: guard
                          "workflow_gate", rule "review-brief", the check's own reason. Both are listed by
                          `audit.py blocks` but count toward no blocked-call limit.
           not completed  a call with neither a PostToolUse nor a PostToolUseFailure, so no outcome yet, when its
                          helper stops (SubagentStop: that helper's calls) or
                          when the run session runs `audit.py blocks` (every earlier run-session call; run.md runs it
                          when a step ends, an item closes and the run ends); guard "", rule "no allow rule or cut off". It
                          means denied (under dontAsk by no allow rule, or by a deny rule) or cut off; the line does not
                          say which.
  agent    SubagentStart and SubagentStop: {"type":"agent","time","event":"start"|"stop","session_id","agent_id",
           "agent_type","transcript","prev"}; transcript is the stop's agent_transcript_path, else "".

Append: the file is opened without O_CREAT and without following a symlink, in a folder that is no symlink, and
locked (exclusive flock, up to about 5 s). Before anything is written its tail is checked: the file ends with a
newline, its last line is a JSON object, and that line's prev is the SHA-256 of the line before it (or the file is the
genesis line alone). Then the new lines go in one append.

Fail closed (spec AC44): in a run, when a PreToolUse cannot be appended (no HOME, a marker that is no absolute run
folder, the file missing or deleted, not a regular file or not writable, the lock not taken, the tail broken, any
error), the hook denies the call with a reason that starts `ordo audit:`. So every later call is denied too and the run
stops (run.md). PushNotification and ToolSearch (which loads a deferred PushNotification; neither touches a project
file) alone pass then, with no line, so the run can still tell the user. Other
events cannot deny: a failure there is one line on stderr and exit 0, and the next call's tail check denies.

Standard library plus guard_bash.py and workflow_gate.py of this folder (and, in a run, guard_run.py through
guard_bash); both workflow_gate decisions fail open (any error, a failed import included, passes); no network, no subprocess. Exit 0 always.
"""
import fcntl
import hashlib
import json
import os
import re
import stat
import sys
import time

sys.dont_write_bytecode = True  # importing guard_bash and guard_run must not write a .pyc

RUN_ENV = "ORDO_PROJECTRUN"
RUN_FOLDER = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9][a-z0-9-]*", re.ASCII)
GENESIS = "ProjectRunGenesis"
MAX_STDIN = 8 << 20
CHUNK = 1 << 16
LOCK_TRIES = 100  # x 50 ms = about 5 s, below the 10 s hook timeout
PASS_BROKEN = ("PushNotification", "ToolSearch")  # let through, unlogged, when the audit is broken: the stop notification
ERROR_MAX = 200  # a failed line keeps this much of the error text (spec Assumption 20)
INPUT_KEYS = ("command", "file_path", "notebook_path", "url", "query", "skill")
HERE = os.path.dirname(os.path.abspath(__file__))
BLOCKS = os.path.join(os.path.dirname(HERE), "skills", "projectrun", "audit.py")
GATE_RULE = "workflow-gate"  # audit.py blocks lists this rule and REVIEW_RULE but counts neither toward a blocked-call limit
REVIEW_RULE = "review-brief"


class Broken(Exception):
    pass


def sha(line):
    return hashlib.sha256(line).hexdigest()


def now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def audit_path(marker):
    """The audit file of the run the marker names, or Broken (as audit.py path, same folder layout)."""
    home = os.environ.get("HOME", "")
    if not os.path.isabs(home):
        raise Broken("no usable HOME")
    if not os.path.isabs(marker) or not RUN_FOLDER.fullmatch(os.path.basename(os.path.normpath(marker))):
        raise Broken("the run marker is no absolute run folder")
    key = hashlib.sha256(os.path.realpath(marker).encode("utf-8")).hexdigest()[:16]
    name = "%s-%s.jsonl" % (os.path.basename(os.path.normpath(marker)), key)
    return os.path.join(home, ".claude", "ordo", "audit", name)


def text(value):
    return value if isinstance(value, str) else ""


def cut(error):
    """The error text cut to ERROR_MAX characters; a word the cut splits is dropped whole, so no fragment of a secret
    is left that the view's secret scan (skills/projectrun/secret_scan.py) would no longer match."""
    if len(error) <= ERROR_MAX:
        return error
    head = error[:ERROR_MAX]
    if not error[ERROR_MAX].isspace():
        m = re.search(r"\s\S*$", head)
        head = head[:m.start()] if m else ""
    return head.rstrip()


def input_of(tool_input):
    if not isinstance(tool_input, dict):
        return ""
    for k in INPUT_KEYS:
        if isinstance(tool_input.get(k), str):
            return tool_input[k]
    return " ".join(tool_input[k] for k in ("subagent_type", "description", "pattern", "path")
                    if isinstance(tool_input.get(k), str) and tool_input[k])


def dumps(record):
    return json.dumps(record, separators=(",", ":"), ensure_ascii=True).encode("ascii")


def read_lines(fd, size, full):
    """(lines, starts at the file's first line): every line when full, else the last two (bytes, no newline)."""
    if size == 0:
        raise Broken("the audit file is empty")
    pos, buf = size, b""
    while pos > 0 and (full or buf.count(b"\n") < 3):
        step = min(CHUNK, pos) if not full else pos
        pos -= step
        buf = os.pread(fd, step, pos) + buf
    if not buf.endswith(b"\n"):
        raise Broken("its last line is not complete")
    lines = buf[:-1].split(b"\n")
    return (lines[1:] if pos > 0 else lines), pos == 0


def tail_hash(lines, first):
    """The SHA-256 of the last line once the tail checks out, else Broken."""
    try:
        last = json.loads(lines[-1])
    except ValueError:
        raise Broken("its last line is not JSON")
    if not isinstance(last, dict):
        raise Broken("its last line is not a JSON object")
    if len(lines) == 1:
        if not (first and last.get("type") == "genesis" and last.get("prev") == ""):
            raise Broken("its only line is not the genesis")
    elif last.get("prev") != sha(lines[-2]):
        raise Broken("its last line does not chain to the line before it")
    return sha(lines[-1])


def lock(fd):
    for _ in range(LOCK_TRIES):
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return
        except OSError:
            time.sleep(0.05)
    raise Broken("the audit file stayed locked")


def append(path, build, full=False):
    """Append the records build(lines) returns, each chained to the one before; lines are the file's lines (all when
    full, else the last two). Broken or OSError when nothing could be appended."""
    folder = os.path.dirname(path)
    st = os.lstat(folder)
    if stat.S_ISLNK(st.st_mode) or not stat.S_ISDIR(st.st_mode):
        raise Broken("the audit folder is a symlink or no folder")
    fd = os.open(path, os.O_RDWR | os.O_APPEND | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            raise Broken("the audit file is no regular file")
        lock(fd)
        lines, first = read_lines(fd, os.fstat(fd).st_size, full)
        prev = tail_hash(lines, first)
        out = []
        for record in build(lines):
            record["prev"] = prev
            line = dumps(record)
            out.append(line + b"\n")
            prev = sha(line)
        view = memoryview(b"".join(out))
        while view:
            view = view[os.write(fd, view):]
    finally:
        os.close(fd)


def write_genesis(path, marker):
    """Make the audit folder (700) and the file (600, never over an existing one) with the genesis line."""
    folder = os.path.dirname(path)
    os.makedirs(os.path.dirname(folder), mode=0o700, exist_ok=True)
    try:
        os.mkdir(folder, 0o700)
    except FileExistsError:
        pass
    dfd = os.open(folder, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        os.fchmod(dfd, 0o700)
    finally:
        os.close(dfd)
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        os.fchmod(fd, 0o600)
        os.write(fd, dumps({"type": "genesis", "time": now(), "run": marker, "prev": ""}) + b"\n")
    finally:
        os.close(fd)


def pending(lines, pick, skip=""):
    """`not completed` records for every call line pick() selects that has no outcome line yet."""
    calls, done = [], set()
    for raw in lines:
        try:
            r = json.loads(raw)
        except ValueError:
            continue
        if not isinstance(r, dict):
            continue
        uid = r.get("tool_use_id")
        if r.get("type") == "outcome":
            done.add(uid)
        elif r.get("type") == "call" and isinstance(uid, str) and uid and uid != skip and pick(r):
            calls.append(uid)
    return [{"type": "outcome", "time": now(), "tool_use_id": u, "outcome": "not completed", "guard": "",
             "rule": "no allow rule or cut off"} for u in dict.fromkeys(calls) if u not in done]


def is_blocks_call(data):
    """True for a run-session Bash call of `python3 -I <plugin>/skills/projectrun/audit.py blocks ...` alone."""
    tool_input = data.get("tool_input")
    cmd = tool_input.get("command") if isinstance(tool_input, dict) else None
    if data.get("tool_name") != "Bash" or text(data.get("agent_id")) or not isinstance(cmd, str) or "blocks" not in cmd:
        return False
    from guard_bash import SEP, tokenize
    try:
        tokens = tokenize(cmd)
    except ValueError:
        return False
    return SEP not in tokens and tokens[:2] == ["python3", "-I"] and len(tokens) > 3 \
        and os.path.normpath(tokens[2]) == BLOCKS and tokens[3] == "blocks"


def pre_tool(data, path, marker):
    tool_input = data.get("tool_input")
    cmd = tool_input.get("command") if isinstance(tool_input, dict) else None
    family, reason, guard = None, None, "guard_bash"
    if data.get("tool_name") == "Bash" and isinstance(cmd, str):
        from guard_bash import RUN_REASON, run_family
        family, reason = run_family(cmd, data, marker), RUN_REASON
    elif data.get("tool_name") in ("Edit", "Write", "NotebookEdit"):  # a protected path (spec AC48)
        from guard_bash import EDIT_REASON, run_edit_family
        family, reason = run_edit_family(data), EDIT_REASON
    if not family:
        gate = workflow_gate_reason(data)
        if gate:
            family, reason, guard = GATE_RULE, gate, "workflow_gate"
    if not family:
        review = review_brief_reason(data)
        if review:
            family, reason, guard = REVIEW_RULE, review, "workflow_gate"
    uid = text(data.get("tool_use_id"))
    call = {"type": "call", "time": now(), "session_id": text(data.get("session_id")),
            "agent_id": text(data.get("agent_id")), "agent_type": text(data.get("agent_type")),
            "tool": text(data.get("tool_name")), "input": input_of(tool_input), "tool_use_id": uid,
            "cwd": text(data.get("cwd"))}
    denied = [{"type": "outcome", "time": now(), "tool_use_id": uid, "outcome": "denied", "guard": guard,
               "rule": family}] if family else []
    if is_blocks_call(data):
        append(path, lambda lines: pending(lines, lambda r: not r.get("agent_id"), uid) + [call] + denied, full=True)
    else:
        append(path, lambda lines: [call] + denied)
    if family:
        deny(reason if guard == "workflow_gate" else reason % family)


def workflow_gate_reason(data):
    """The workflow gate's deny reason for this call (workflow_gate.gate_decision, the function the gate itself runs),
    or None. Fails open as the gate does: any error, a failed import of workflow_gate.py included, is None."""
    try:
        from workflow_gate import gate_decision
        return gate_decision(data)
    except Exception:
        return None


def review_brief_reason(data):
    """The review-brief check's deny reason for this call (workflow_gate.review_decision, the function its hook runs),
    or None. Fails open as the hook does: any error, a failed import of workflow_gate.py included, is None."""
    try:
        from workflow_gate import review_decision
        return review_decision(data)
    except Exception:
        return None


def deny(reason):
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny",
                                             "permissionDecisionReason": reason}}))


def handle(data, marker):
    event = data.get("hook_event_name")
    path = audit_path(marker)
    if event == GENESIS:
        write_genesis(path, marker)
    elif event == "PreToolUse":
        pre_tool(data, path, marker)
    elif event == "PostToolUseFailure":
        append(path, lambda lines: [{"type": "outcome", "time": now(), "tool_use_id": text(data.get("tool_use_id")),
                                     "outcome": "failed", "guard": "", "rule": "", "error": cut(text(data.get("error")))}])
    elif event == "PostToolUse":
        append(path, lambda lines: [{"type": "outcome", "time": now(), "tool_use_id": text(data.get("tool_use_id")),
                                     "outcome": "allowed", "guard": "", "rule": ""}])
    elif event in ("SubagentStart", "SubagentStop"):
        aid = text(data.get("agent_id"))
        line = {"type": "agent", "time": now(), "event": "start" if event == "SubagentStart" else "stop",
                "session_id": text(data.get("session_id")), "agent_id": aid, "agent_type": text(data.get("agent_type")),
                "transcript": text(data.get("agent_transcript_path")) if event == "SubagentStop" else ""}
        if event == "SubagentStart":
            append(path, lambda lines: [line])
        else:
            append(path, lambda lines: pending(lines, lambda r: aid and r.get("agent_id") == aid) + [line], full=True)


def main():
    marker = os.environ.get(RUN_ENV, "")
    if not marker:
        return
    data = None
    try:
        raw = sys.stdin.buffer.read(MAX_STDIN + 1)
        if len(raw) > MAX_STDIN:
            raise Broken("the payload is over 8 MB")
        data = json.loads(raw)
        if not isinstance(data, dict):
            raise Broken("the payload is not a JSON object")
        sys.path.insert(0, HERE)
        handle(data, marker)
    except Exception as e:
        why = str(e) if isinstance(e, Broken) else "%s: %s" % (type(e).__name__, getattr(e, "strerror", None) or e)
        event = data.get("hook_event_name") if isinstance(data, dict) else None
        if event in ("PreToolUse", None) and not (isinstance(data, dict) and data.get("tool_name") in PASS_BROKEN):
            deny("ordo audit: the run's audit log cannot be written (%s), so this call is denied, and so is every "
                 "later call. Stop the run (run.md, Stop the run, reason `audit log failed`): send the stop "
                 "notification and end; nothing else can run. %s=%s is set (from the project's .claude/settings.local.json "
                 "env or the environment): if no project run is going, remove that env entry by hand outside Claude "
                 "Code and start a new session." % (why, RUN_ENV, marker))
        else:
            print("audit_hook: no line written (%s)" % why, file=sys.stderr)


if __name__ == "__main__":
    main()
    sys.exit(0)
