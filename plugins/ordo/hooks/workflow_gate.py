#!/usr/bin/env python3
"""Workflow gate hook (ordo plugin): a per-session record that the main session has loaded ordo:workflow.

Run as `workflow_gate.py <entry>` with the hook JSON on stdin. Entry points:
  reset   SessionStart (any source) and SessionEnd: remove this session's record, whatever the switch says.
  record  PostToolUse Skill: write the record when tool_name is Skill, tool_input.skill is exactly ordo:workflow
          (a bare `workflow` does not count), tool_response.success is true, agent_id is missing or empty (main
          session) and the switch is not off.
  remind  UserPromptSubmit, switch not off: a prompt that is a typed `/ordo:workflow` (alone, or followed by
          whitespace and arguments) writes the record and prints nothing; any other prompt, with no record, prints
          WORKFLOW_LINE (also when the store is unusable or the session ID is missing: the model should still load
          the skill). A prompt starting `<task-notification>` (an injected background notice) prints and records nothing.
  gate    PreToolUse (next to the guard in its Bash|Edit|Write|NotebookEdit entry; one matcher's hooks may run in
          parallel): print a PreToolUse deny with the reason gate_decision(payload) returns (GATE_REASON: load
          ordo:workflow with the Skill tool, then retry), which it does when the call is Edit, Write, or Bash
          whose command runs `git commit` (see commits(); `--help` and `-h` do not commit), agent_id is missing or empty (main session), the session
          ID is a non-empty string, the switch is not off, the session has no record and the record could be written
          now (record_writable()). Anything else passes silently: other tools (NotebookEdit too), helpers, an unusable
          store, a store that does not take the record. ORDO_PROJECTRUN
          gives no exemption. The user's own `! git commit` is not a model tool call and is assumed to raise no
          PreToolUse (AC7; an assumption, not exercised yet: a live interactive check will confirm it). In a project
          run audit_hook.py asks gate_decision too, to write the deny as a `denied` line (guard workflow_gate, rule
          workflow-gate).
  review  PreToolUse on Agent (its own hooks.json entry, matcher Agent): print a PreToolUse deny with the reason
          review_decision(payload) returns (REVIEW_REASON: sort what the dev flagged, then add a `Dev-flagged items:`
          list to the brief and retry), which it does when tool_name is Agent, tool_input.subagent_type is exactly
          ordo:code-reviewer, agent_id is missing or empty (main session), the switch is not off and the prompt holds no
          valid list (see dev_flagged_list_valid()). A missing or non-string prompt passes. It never reads the load record
          or the store and needs no session_id; the check is separate from the gate. A re-review sent with SendMessage is
          not checked. It checks that the list is there, not that it is true. In a project run audit_hook.py asks
          review_decision too, to write the deny as a `denied` line (guard workflow_gate, rule review-brief).

The store: folder ~/.config/ordo/workflow-gate/, mode 700, created if missing (with any missing parent, at the umask;
a folder another process made meanwhile is used). ~/.config is followed when it is a symlink, as the sibling hooks
do; the ordo and workflow-gate folders are opened without following a symlink; a symlink there, a store folder whose mode
is not exactly 700, a HOME that is unset or not absolute, or any OS error makes the store
unusable (the callers then let every call through). A record file is named by the first 16 hex of the
sha256 of the session ID, mode 600, written atomically (temp file in the store folder, then rename), and holds
only the time it was written (epoch seconds). Each write deletes records older than 30 days: only files whose
name is 16 lower-case hex and whose content is such a time; foreign and unreadable files are left alone,
except temp files (`.tmp-<16 hex>-<hex>`) older than a minute, which a killed write left.
Before the gate denies, record_writable() tries the write: it writes a temp file as write_record does and removes it,
never renaming it to the record; no new file, no room for the data or a folder at the record's name means no deny, so
a store that cannot take the record never leaves a session refused for good.
Helpers for the other entry points: record_writable(session_id), write_record(session_id) (True on success),
has_record(session_id), remove_record(session_id) (never creates the store), gate_is_off(cwd).

Switch: `ordo workflow_gate: on|off`, read with guard_bash.switch_value; <payload cwd>/CLAUDE.md beats
$HOME/.claude/CLAUDE.md, default on (the rule of guard_bash.guard_is_off, for its own key: `ordo guard_hook`
has no effect here). `reset` removes the record whatever the switch says. `review` follows the same switch.

Fails open: any error (a failed guard_bash import too), bad or empty stdin, stdin over 8 MB (not read), a payload
that is not an object gives exit 0 with empty stdout and stderr; a payload with no session_id string records nothing
(remind still prints its line) and is never denied by gate. The usage log is never read. Standard library only; no network, no subprocess.
"""
import hashlib
import json
import os
import re
import stat
import sys
import time

STORE = (".config", "ordo", "workflow-gate")
RECORD = re.compile(r"[0-9a-f]{16}")
MAX_AGE = 30 * 86400
DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
TEMP = re.compile(r"\.tmp-[0-9a-f]{16}-[0-9a-f]+")  # temp_name()'s file names
STALE_TEMP = 60  # seconds: a temp file this old was left by a killed write
MAX_STDIN = 8 << 20
WORKFLOW_SKILL = "ordo:workflow"
TYPED = re.compile(r"/ordo:workflow(?:\s|$)")  # a typed command, alone or followed by its arguments
# goal_context.WORKFLOW_LINE, word for word (this hook imports only guard_bash; scripts/test-workflow-gate.sh checks the two match)
WORKFLOW_LINE = "ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills)."
GATED_TOOLS = ("Edit", "Write")
# xargs options that take the next word as their value (GNU and BSD)
XARGS_ARG_OPTS = {"-a", "-d", "-E", "-I", "-J", "-L", "-n", "-P", "-R", "-s", "-S", "--arg-file", "--delimiter",
                  "--eof", "--max-lines", "--max-args", "--max-procs", "--max-chars", "--process-slot-var"}
REVIEWER = "ordo:code-reviewer"
LABEL = re.compile(r"[\s#>*_+\-\u2022`]*(?:\d+[.)][\s#>*_`]*)?dev-flagged items[*_`]*:[*_`]*", re.IGNORECASE)  # decoration, then the label
ITEM = re.compile(r"(?:[-*+\u2022]|\d+[.)])\s+\S")  # a non-indented list line: marker, space, text
MARKER = re.compile(r"(?:[-*+\u2022]|\d+[.)])\s+")
# the three words as whole words: `_` and Markdown decoration around them do not hide them, letters and digits do
SORTED_WORDS = re.compile(r"(?<![^\W_])(?:fixed|decided|parked)(?![^\W_])", re.IGNORECASE)
NONE_FIRST = re.compile(r"[\s*_`(]*none(?![^\W_])", re.IGNORECASE)  # `none` as the first word, decoration before it allowed
GATE_REASON = ("Blocked by the ordo workflow gate: this session has not loaded the ordo:workflow skill. Load it first "
               "with the Skill tool (skill \"ordo:workflow\"), then retry this call.")


def record_name(session_id):
    """The record file name for a session ID, or None when the ID is not a non-empty string."""
    if not isinstance(session_id, str) or not session_id:
        return None
    return hashlib.sha256(session_id.encode("utf-8")).hexdigest()[:16]


def open_store(create):
    """A file descriptor of the store folder, or None when it is unusable (or missing and create is false)."""
    home = os.environ.get("HOME", "")
    if not home or not os.path.isabs(home):
        return None
    fd = None
    try:
        config = os.path.join(home, STORE[0])
        if create:
            try:
                os.mkdir(config, 0o700)
            except FileExistsError:  # already there, or made by another process meanwhile
                pass
        fd = os.open(config, os.O_RDONLY | os.O_DIRECTORY)  # a symlinked ~/.config is followed, as the sibling hooks do
        for part in STORE[1:]:
            made = False
            if create:
                try:
                    os.mkdir(part, 0o700, dir_fd=fd)
                    made = True
                except FileExistsError:
                    pass
            nxt = os.open(part, DIR_FLAGS, dir_fd=fd)  # O_NOFOLLOW: a symlinked ordo or workflow-gate folder fails here
            os.close(fd)
            fd = nxt
            if made:
                os.fchmod(fd, 0o700)
        if stat.S_IMODE(os.fstat(fd).st_mode) != 0o700:  # wider: others could plant a record; narrower: no write
            return None
        out, fd = fd, None
        return out
    except OSError:
        return None
    finally:
        if fd is not None:
            os.close(fd)


def temp_name(name):
    """A new temp file name for the record name."""
    return ".tmp-%s-%s" % (name, os.urandom(4).hex())


def write_temp(fd, tmp):
    """Create the file tmp (mode 600) in the store folder fd and write the time into it; raises OSError."""
    tfd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=fd)
    try:
        os.fchmod(tfd, 0o600)
        os.write(tfd, b"%d\n" % int(time.time()))
    finally:
        os.close(tfd)


def discard(fd, tmp):
    """Remove the temp file tmp from the store folder fd, if it can be."""
    try:
        os.unlink(tmp, dir_fd=fd)
    except OSError:
        pass


def record_writable(session_id):
    """True when this session's record could be written now: the store is usable, no folder sits at the record's name,
    and a temp file holding the time can be written and removed again. Never makes a record."""
    name = record_name(session_id)
    if name is None:
        return False
    fd = open_store(create=True)
    if fd is None:
        return False
    tmp = temp_name(name)
    try:
        try:
            if stat.S_ISDIR(os.stat(name, dir_fd=fd, follow_symlinks=False).st_mode):
                return False  # the rename onto the record name would fail
        except FileNotFoundError:
            pass
        write_temp(fd, tmp)
        os.unlink(tmp, dir_fd=fd)
        return True
    except OSError:
        discard(fd, tmp)
        return False
    finally:
        os.close(fd)


def write_record(session_id):
    """Write this session's record atomically; True on success, False on any failure."""
    name = record_name(session_id)
    if name is None:
        return False
    fd = open_store(create=True)
    if fd is None:
        return False
    try:
        tmp = temp_name(name)
        try:
            write_temp(fd, tmp)
            os.replace(tmp, name, src_dir_fd=fd, dst_dir_fd=fd)
        except OSError:
            discard(fd, tmp)
            return False
        sweep(fd)
        return True
    finally:
        os.close(fd)


def sweep(fd):
    """Delete records older than MAX_AGE in the store folder fd; leave every other file alone."""
    cutoff = time.time() - MAX_AGE
    try:
        names = os.listdir(fd)
    except OSError:
        return
    for n in names:
        if TEMP.fullmatch(n):
            try:
                if os.stat(n, dir_fd=fd, follow_symlinks=False).st_mtime < time.time() - STALE_TEMP:
                    os.unlink(n, dir_fd=fd)
            except OSError:
                pass
            continue
        if not RECORD.fullmatch(n):
            continue
        try:
            # O_NOFOLLOW: a symlink fails to open; O_NONBLOCK: a FIFO does not hang; reading a folder fails
            rfd = os.open(n, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd)
            try:
                text = os.read(rfd, 32).decode("ascii").strip()
            finally:
                os.close(rfd)
            if text.isdigit() and int(text) < cutoff:
                os.unlink(n, dir_fd=fd)
        except (OSError, ValueError):
            continue


def has_record(session_id):
    """True when this session's record is a regular file in a usable store (a symlink does not count)."""
    name = record_name(session_id)
    if name is None:
        return False
    fd = open_store(create=False)
    if fd is None:
        return False
    try:
        return stat.S_ISREG(os.stat(name, dir_fd=fd, follow_symlinks=False).st_mode)
    except OSError:
        return False
    finally:
        os.close(fd)


def remove_record(session_id):
    """Remove this session's record (a symlink there is removed, never its target); never creates the store."""
    name = record_name(session_id)
    if name is None:
        return
    fd = open_store(create=False)
    if fd is None:
        return
    try:
        os.unlink(name, dir_fd=fd)  # a folder there raises: left alone
    except OSError:
        pass
    finally:
        os.close(fd)


def gate_is_off(cwd):
    """True when the winning `ordo workflow_gate:` line says off: <cwd>/CLAUDE.md (cwd absolute) beats
    $HOME/.claude/CLAUDE.md, read with guard_bash.switch_value. A failed import of guard_bash raises; the
    entry wrapper turns that into a silent exit 0 (the call passes)."""
    sys.dont_write_bytecode = True  # importing guard_bash must not write a .pyc
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from guard_bash import switch_value
    paths = []
    if isinstance(cwd, str) and os.path.isabs(cwd):
        paths.append(os.path.join(cwd, "CLAUDE.md"))
    home = os.environ.get("HOME", "")
    if home:
        paths.append(os.path.join(home, ".claude", "CLAUDE.md"))
    for path in paths:
        value = switch_value(path, "workflow_gate")
        if value:
            return value == "off"
    return False


def reset(data):
    """SessionStart (any source) and SessionEnd: the gate closes again. Runs whatever the switch says."""
    remove_record(data.get("session_id"))


def record(data):
    """PostToolUse Skill: write the record for a successful main-session load of ordo:workflow, switch not off.
    Only the exact name counts: a bare `workflow` could be another plugin's skill."""
    tool_input = data.get("tool_input")
    response = data.get("tool_response")
    if (data.get("tool_name") != "Skill" or not isinstance(tool_input, dict) or tool_input.get("skill") != WORKFLOW_SKILL
            or not isinstance(response, dict) or response.get("success") is not True or data.get("agent_id")):
        return
    if not gate_is_off(data.get("cwd")):
        write_record(data.get("session_id"))


def remind(data):
    """UserPromptSubmit: a typed /ordo:workflow writes the record and prints nothing; otherwise, with no record, print
    the workflow line (also when the store is unusable or the session ID is missing). An injected
    <task-notification> prompt is no user message: nothing printed, nothing recorded. Switch off: nothing at all."""
    prompt = data.get("prompt")
    prompt = prompt if isinstance(prompt, str) else ""
    if prompt.startswith("<task-notification>") or gate_is_off(data.get("cwd")):
        return
    session_id = data.get("session_id")
    if TYPED.match(prompt):
        write_record(session_id)
    elif not has_record(session_id):
        sys.stdout.write(WORKFLOW_LINE + "\n")


def commits(cmd, depth=0):
    """True when the Bash command runs `git commit`, by guard_bash's tokenizer, heredoc split and prefix strip: each
    segment between unquoted separators, past the prefixes guard_bash looks through and `command` and `xargs`; a
    `bash|sh|zsh -c` string and a heredoc fed to a shell are walked as commands, to guard_bash.MAX_DEPTH. A part the
    tokenizer cannot split (unclosed quote) or nested deeper does not count. A failed import of guard_bash raises."""
    sys.dont_write_bytecode = True
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import guard_bash as g
    if depth > g.MAX_DEPTH:
        return False
    cleaned, shell_bodies = g.split_heredocs(cmd)
    try:
        tokens = g.tokenize(cleaned)
    except ValueError:
        tokens = []
    segment = []
    for tok in tokens + [g.SEP]:
        if tok is not g.SEP:
            segment.append(tok)
        elif segment_commits(g, segment, depth):
            return True
        else:
            segment = []
    return any(commits(body, depth + 1) for body in shell_bodies)


def segment_commits(g, tokens, depth):
    """True when one segment's argv runs `git commit` (see commits)."""
    while True:
        tokens = g.strip_prefixes(tokens)
        if not tokens:
            return False
        name = os.path.basename(tokens[0])
        if name == "command":
            rest = g.skip_opts(tokens[1:], ())
            if any("v" in t or "V" in t for t in tokens[1:len(tokens) - len(rest)]):
                return False  # command -v / -V (in any of its options) only names the command
            tokens = rest
        elif name == "xargs":
            tokens = g.skip_opts(tokens[1:], XARGS_ARG_OPTS)
        else:
            break
    if name == "git":
        sub, rest = g.git_subcommand(tokens[1:])
        return sub == "commit" and not any(a in ("--help", "-h") for a in rest)  # help commits nothing
    if name in ("bash", "sh", "zsh"):
        args = tokens[1:]
        for i, a in enumerate(args):
            if g.SHELL_C.match(a) and i + 1 < len(args):
                return commits(args[i + 1], depth + 1)
    return False


def gated(data):
    """True when the call is one the gate refuses before the load: Edit, Write, or Bash running `git commit`."""
    tool = data.get("tool_name")
    if tool in GATED_TOOLS:
        return True
    tool_input = data.get("tool_input")
    cmd = tool_input.get("command") if isinstance(tool_input, dict) else None
    return tool == "Bash" and isinstance(cmd, str) and commits(cmd)


def gate_decision(data):
    """GATE_REASON when the gate denies this PreToolUse payload (a gated call of the main session that has no record,
    switch not off, the record writable now), else None. Leaves nothing but the store folder (record_writable's temp
    file is removed); a failed guard_bash import raises.
    gate and, in a project run, audit_hook.py both call it, so the two decisions are one."""
    session_id = data.get("session_id")
    if record_name(session_id) is None or data.get("agent_id") or not gated(data) or gate_is_off(data.get("cwd")):
        return None  # no session ID: no record could ever open the gate, so it fails open
    if has_record(session_id) or not record_writable(session_id):
        return None
    return GATE_REASON


def gate(data):
    """PreToolUse: print the deny gate_decision returns, if any."""
    reason = gate_decision(data)
    if reason:
        sys.stdout.write(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }}) + "\n")


REVIEW_REASON = ("Blocked by the ordo review-brief check: the brief for ordo:code-reviewer has no valid `Dev-flagged items:` "
                 "list. First sort every item the dev report flagged (anything under Consequences, Outside scope, Not "
                 "verified or Risks): fix it, decide it, or park it. Then add the line `Dev-flagged items:` to the brief, "
                 "followed by one list line per item, each saying fixed, decided or parked, for example "
                 "`- <item>: fixed, <how>`. fixed = changed before this review; decided = settled by the architect, or by "
                 "the user where the question rule sends it there; parked = on the low-priority list or in the plan. When "
                 "no dev report is behind this review, write `Dev-flagged items: none`. Start each item with a list "
                 "marker at the line start, keep the list free of blank lines and end it with a blank line, then retry "
                 "the same dispatch.")


def dev_flagged_list_valid(prompt):
    """True when the brief holds at least one valid `Dev-flagged items:` list (a label at a line start, case ignored,
    behind Markdown decoration); one valid list among several labels is enough. A list is valid when its first item
    starts with the word `none` (the text on the label's line, or the only item), or when it has at least one item and
    each item holds one of the three words. An item is the text on the label's line or a non-indented list line, plus
    the indented lines under it; blank lines before the first item are ignored; the list ends at a blank line after an
    item or at a non-indented line that is not a list line. One pass over the lines (no rescan per label)."""
    lines = prompt.splitlines()
    n = len(lines)
    blank = [not line.strip() for line in lines]
    listing = [not blank[k] and lines[k][0] not in " \t" and bool(ITEM.match(lines[k])) for k in range(n)]
    plain = [blank[k] or lines[k][0] not in " \t" for k in range(n)]  # a line that ends an item: blank or not indented
    word = [bool(SORTED_WORDS.search(line)) for line in lines]
    # end[k]: the first line after k that ends an item started at k; has[k]: some line in k..end[k]-1 holds a word
    end = [n] * (n + 1)
    has = [False] * (n + 1)
    for k in range(n - 1, -1, -1):
        end[k] = k + 1 if k + 1 >= n or plain[k + 1] else end[k + 1]
        has[k] = word[k] or (end[k] > k + 1 and has[k + 1])
    # chain[k] (k a list line): every item from k to the end of the list holds a word; single[k]: k is the only item
    chain = [False] * (n + 1)
    single = [False] * (n + 1)
    for k in range(n - 1, -1, -1):
        if listing[k]:
            t = end[k]
            more = t < n and listing[t]
            single[k] = not more
            chain[k] = has[k] and (chain[t] if more else True)
    for i, line in enumerate(lines):
        m = LABEL.match(line)
        if not m:
            continue
        first = line[m.end():].strip(" \t*_`")
        if first:
            t = end[i]
            if NONE_FIRST.match(first) or ((SORTED_WORDS.search(first) or (end[i] > i + 1 and has[i + 1])) and (not (t < n and listing[t]) or chain[t])):
                return True
            continue
        k = i + 1
        while k < n and blank[k]:
            k += 1
        if k < n and listing[k] and ((single[k] and NONE_FIRST.match(MARKER.sub("", lines[k], 1))) or chain[k]):
            return True
    return False


def review_decision(data):
    """REVIEW_REASON when the review-brief check denies this PreToolUse payload (an Agent call of the main session
    for ordo:code-reviewer whose prompt holds no valid list, switch not off), else None. Reads the switch files only:
    never the load record or the store. A failed guard_bash import raises. review and, in a project run,
    audit_hook.py both call it, so the two decisions are one."""
    tool_input = data.get("tool_input")
    if (data.get("tool_name") != "Agent" or not isinstance(tool_input, dict) or tool_input.get("subagent_type") != REVIEWER
            or data.get("agent_id")):
        return None
    prompt = tool_input.get("prompt")
    if not isinstance(prompt, str) or dev_flagged_list_valid(prompt) or gate_is_off(data.get("cwd")):
        return None
    return REVIEW_REASON


def review(data):
    """PreToolUse on Agent: print the deny review_decision returns, if any."""
    reason = review_decision(data)
    if reason:
        sys.stdout.write(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }}) + "\n")


ENTRIES = {"reset": reset, "record": record, "remind": remind, "gate": gate, "review": review}


def main(argv):
    entry = ENTRIES.get(argv[0]) if argv else None
    if entry is None:
        return
    raw = sys.stdin.buffer.read(MAX_STDIN + 1)
    if len(raw) > MAX_STDIN:
        return
    data = json.loads(raw)
    if isinstance(data, dict):
        entry(data)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except BaseException:  # fail open and silent: a gate bug must never disturb a session
        pass
    sys.exit(0)
