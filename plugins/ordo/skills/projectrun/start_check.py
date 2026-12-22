#!/usr/bin/env python3
"""Start check (ordo plugin, /ordo:projectrun): may this project run start, and leftover run allow rules removed.

    python3 -I start_check.py check <project-root> <run-folder>
    python3 -I start_check.py cleanup <project-root>
    python3 -I start_check.py genesis <project-root> <run-folder>

check runs every test below and prints one line `refused: <problem>` per problem on stdout, all of them, then exits 2;
with no problem it prints one `ok:` line and exits 0. It changes nothing.
- The run index (<run-folder>/index.md, format: run-folder.md) can be read; its `Project plan:` line names the project
  plan, its status table each item's spec and plan.
- The project plan, and every item's spec and plan, exist as files; specs under docs/specs/, plans under docs/plans/.
- The project spec is the first docs/specs/<...>.md path in the project plan's `## Requirements` section (the
  consult-panel plan format points there at the spec); it exists.
- Each plan is approved (spec Assumption 1): it has a `Changes after the panel` heading, and no line above its first
  `## ` heading says "not approved" or "superseded" (any case).
- The project plan has a `## Combined check` section (ordo:projectrun prepare step 6 writes it).
- The project plan has a line `Target branch: <branch>` (prepare step 4; backticks and a final period allowed) and
  that branch exists in the project's git repository; the run never creates it.
- The run folder's .gitignore ignores /transcripts/, read as transcript_archive.py reads it (fails closed).
- `usage_capture.py read` (same folder), run with ORDO_USAGE_NOW cleared, gives a fresh 7-day reading.
- No run marker is left over (spec AC7, assumption 21): `.claude/settings.local.json` has no `env.ORDO_PROJECTRUN` entry
  that the cleanup record does not explain (an entry equal to the record's own marker). Any session opened in the
  project would run under the guard and audit of a run that is not going. The fix line says to remove that entry
  (the value is not printed). A settings file that cannot be read is not judged here (cleanup reports it).
- Claude Code trusts the project folder itself (spec AC39): the root as given (made absolute), its physical path or
  its git top-level (the first folder upwards with a `.git`) has `hasTrustDialogAccepted` true in its ~/.claude.json
  `projects[<folder>]` entry. A trusted folder above does not count (`claude --bg` refused a separate repo root under
  a trusted parent, T3e live run), and neither does the HOME entry. The refusal says to run `claude` in that folder
  once and accept the trust question. Should Claude Code still refuse, the launch fails with "Workspace not trusted".
  Only that key is read and nothing from the file is printed; a file that cannot be read is "trust unknown" and
  refused.

cleanup removes the allow rules and the run marker (`env.ORDO_PROJECTRUN`) a run wrote into
<project-root>/.claude/settings.local.json and did not remove (a crash, a kill), and the deny rules a record of an earlier version lists (runs no longer write deny rules: the guard
hook denies protected-path edits instead, spec AC48). The marker is a record file outside the project:
    ~/.config/ordo/projectrun-allow/<key>.json    {"rules": ["<allow rule>", ...], "deny": ["<deny rule>", ...],
                                                   "env": {"ORDO_PROJECTRUN": "<value>"}}
("deny" and "env" are optional: a record without them, as before 0.32.0, removes allow rules only)
where <key> is the first 16 hex digits of the SHA-256 of the project root's physical path (UTF-8). The launch
(allow_rules.py add, same folder) writes the record before it adds the rules, listing only rules that were not already
in permissions.allow (deny rules: permissions.deny); allow_rules.py remove runs this same cleanup at a stop and at the
end. cleanup removes from permissions.allow every entry equal to a recorded rule, and from permissions.deny every
entry equal to a recorded deny rule, and from env every recorded key whose value is the recorded one (a changed value
stays; an env object left empty is dropped), keeps every other entry and key, writes the file back whole (temp file, then rename; 2-space JSON, so a file in
Claude Code's own layout keeps every other line as it was, except the comma the new last entry of a list loses),
then deletes the record. It prints `removed: <rule>` for
each allow rule, `removed deny: <rule>` for each deny rule and `removed env: <key>=<value>` for each env entry taken out, and one `cleanup:` line at the end. No record: nothing to do, exit 0. Exit 1, nothing changed and
the record kept: the record or settings.local.json cannot be read or parsed, is a symlink or not a regular file, or
the write fails.

genesis (spec AC42, after the launch yes) starts the run's audit log (format: hooks/audit_hook.py; file: audit.py
path). It checks that the plugin's hooks.json registers hooks/audit_hook.py for PreToolUse, PostToolUse and
PostToolUseFailure (matcher `*`) and for SubagentStart and SubagentStop, runs that registered command with ORDO_PROJECTRUN=<run-folder> and the
payload {"hook_event_name": "ProjectRunGenesis"} (through `sh -c`, as Claude Code runs a hook command), and accepts only when the hook made the audit file (mode 600, a
folder of mode 700, no symlink) holding exactly the genesis line of this run. It then writes the line `genesis
<sha256 of that line> <audit file name>` to <run-folder>/audit-chain.txt (a new file) and prints `audit: <path>` and
one `ok:` line. Refused (exit 2, `refused:` lines): the hook not registered, or it wrote no such line; an audit file
already there with no audit-chain.txt. A restart (audit-chain.txt there) writes nothing: it runs audit.py's verify
and passes only on an intact chain.

Exit codes: 0 passed / cleaned; 1 cleanup failed; 2 refused or usage. Standard library plus transcript_archive.py,
run_index.py and audit.py (same folder); check spawns `git` and usage_capture.py, genesis the audit hook; no network.
"""
import hashlib
import json
import os
import re
import stat
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC_PATH = re.compile(r"docs/specs/[A-Za-z0-9._/-]+\.md")
TARGET = re.compile(r"[-*]?\s*Target branch:\s*`?([^`\s]+?)`?\.?\s*")
MARKER = "ORDO_PROJECTRUN"  # the run marker the launch writes under env in .claude/settings.local.json
APPROVED = re.compile(r"#+\s*Changes after the panel\s*")


def read_text(path):
    """The text of a regular file, or None when it is missing or cannot be read."""
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except (OSError, UnicodeDecodeError):
        return None


def under(path, folder):
    """True when the relative path stays inside folder (e.g. docs/specs) after normalising."""
    norm = os.path.normpath(path)
    return not os.path.isabs(path) and norm.startswith(folder + "/")


def plan_problems(root, rel, what):
    """Refusal lines for one plan: missing, outside docs/plans, or not approved; plus its text (None when missing)."""
    if not under(rel, "docs/plans"):
        return ["%s %s is not under docs/plans/" % (what, rel)], None
    text = read_text(os.path.join(root, rel))
    if text is None:
        return ["missing %s: %s" % (what, rel)], None
    lines = text.split("\n")
    top = []
    for line in lines:
        if line.startswith("## "):
            break
        top.append(line.lower())
    if not any(APPROVED.fullmatch(line.rstrip()) for line in lines):
        return ["%s not approved: %s has no \"Changes after the panel\" section" % (what, rel)], text
    if any("not approved" in line or "superseded" in line for line in top):
        return ["%s not approved: %s is marked not approved or superseded at its top" % (what, rel)], text
    return [], text


def spec_problems(root, rel, what):
    if not under(rel, "docs/specs"):
        return ["%s %s is not under docs/specs/" % (what, rel)]
    if read_text(os.path.join(root, rel)) is None:
        return ["missing %s: %s" % (what, rel)]
    return []


def section(text, heading):
    """The lines of a `## heading` section, up to the next `## ` heading; None when there is none."""
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if line.rstrip() == heading:
            out = []
            for rest in lines[i + 1:]:
                if rest.startswith("## "):
                    break
                out.append(rest)
            return out
    return None


def document_problems(root, run):
    sys.path.insert(0, HERE)
    import run_index

    try:
        text = run_index.read_index(os.path.join(run, "index.md"))
        lines, rows = run_index.parse(text)
    except run_index.Corrupt as e:
        return ["run index unreadable: %s" % e]
    out = []
    plans = [line[len("Project plan:"):].strip() for line in lines if line.startswith("Project plan:")]
    if not plans or not plans[0]:
        out.append("run index names no project plan (no \"Project plan:\" line)")
    else:
        pp = plans[0]
        found, ptext = plan_problems(root, pp, "project plan")
        out += found
        if ptext is not None:
            req = section(ptext, "## Requirements")
            spec = next((m.group(0) for line in req or [] for m in [SPEC_PATH.search(line)] if m), None)
            if spec is None:
                out.append("project spec unknown: %s names no docs/specs/ path under ## Requirements" % pp)
            else:
                out += spec_problems(root, spec, "project spec")
            if section(ptext, "## Combined check") is None:
                out.append("no combined check: %s has no \"## Combined check\" section" % pp)
            out += branch_problems(root, ptext, pp)
    for i, item, _ in rows:
        spec, plan = run_index.cells(lines[i].rstrip())[2:]
        out += spec_problems(root, spec, "spec of item %s" % item)
        out += plan_problems(root, plan, "plan of item %s" % item)[0]
    return out


def branch_problems(root, ptext, pp):
    m = next((m for line in ptext.split("\n") for m in [TARGET.fullmatch(line)] if m), None)
    if m is None:
        return ["no target branch: %s has no \"Target branch: <branch>\" line" % pp]
    branch = m.group(1)
    try:
        r = subprocess.run(["git", "-C", root, "rev-parse", "--verify", "--quiet", "refs/heads/%s^{commit}" % branch],
                           stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20)
        exists = r.returncode == 0
    except (OSError, subprocess.SubprocessError):
        exists = False
    return [] if exists else ["target branch missing: %s does not exist in %s (the run never creates it)" % (branch, root)]


def ignore_problems(run):
    sys.path.insert(0, HERE)
    import transcript_archive

    if transcript_archive.ignored(run):
        return []
    return ["transcripts not ignored: %s/.gitignore does not ignore /transcripts/" % run]


def usage_problems():
    env = {k: v for k, v in os.environ.items() if k != "ORDO_USAGE_NOW"}
    try:
        r = subprocess.run([sys.executable, "-I", os.path.join(HERE, "usage_capture.py"), "read"], env=env,
                           stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=20)
        if r.returncode == 0:
            return []
    except (OSError, subprocess.SubprocessError):
        pass
    return ["no 7-day reading: no fresh usage reading in ~/.config/ordo/rate-limits.json (status-line.md)"]


def git_top(path):
    """The folder at or above path that holds a `.git` (a folder, or the file of a worktree): the git top-level; None
    when there is none."""
    while True:
        if os.path.lexists(os.path.join(path, ".git")):
            return path
        parent = os.path.dirname(path)
        if parent == path:
            return None
        path = parent


def trusted(path, projects, homes):
    """True when the ~/.claude.json entry of exactly this folder has the trust key true. A folder above does not count
    (`claude --bg` refused a separate repo root under a trusted parent, T3e live run), and the HOME entry never does
    (Claude Code keeps home trust for one session only)."""
    entry = projects.get(path) if path not in homes else None
    return isinstance(entry, dict) and entry.get("hasTrustDialogAccepted") is True


def trust_problems(root):
    home = os.environ.get("HOME", "")
    try:
        if not os.path.isabs(home):
            raise OSError("no usable HOME")
        with open(os.path.join(home, ".claude.json"), encoding="utf-8") as f:
            projects = json.load(f)["projects"]
        if not isinstance(projects, dict):
            raise ValueError("projects is not an object")
        homes = {os.path.abspath(home), os.path.realpath(home)}
        real = os.path.realpath(root)
        folders = {os.path.abspath(root), real, git_top(real)} - {None}
        values = [trusted(p, projects, homes) for p in folders]
    except Exception:  # nothing from the file is printed, only that it could not be read
        return ["trust unknown: cannot read the trust setting for %s in ~/.claude.json" % root]
    if True in values:
        return []
    return ["not trusted: Claude Code does not trust %s: run `claude` in that folder once and accept the trust question"
            % root]


def marker_problems(root):
    """Refusal line when settings.local.json holds an env.ORDO_PROJECTRUN entry the cleanup record does not explain."""
    try:
        env = read_json(os.path.join(root, ".claude", "settings.local.json"))[0].get("env")
    except (OSError, ValueError, AttributeError):
        return []
    if not isinstance(env, dict) or MARKER not in env:
        return []
    try:
        explained = read_json(record_path(root))[0]["env"][MARKER] == env[MARKER]
    except (OSError, ValueError, LookupError, TypeError):
        explained = False
    if explained:
        return []
    return ["run marker left over: %s/.claude/settings.local.json has an env.%s entry no run record explains: remove "
            "that entry" % (root, MARKER)]


def check(root, run):
    problems = (document_problems(root, run) + ignore_problems(run) + usage_problems() + trust_problems(root)
                + marker_problems(root))
    for p in problems:
        print("refused: %s" % p)
    if problems:
        return 2
    print("ok: every start check passed")
    return 0


def record_path(root):
    key = hashlib.sha256(os.path.realpath(root).encode("utf-8")).hexdigest()[:16]
    return os.path.join(os.environ.get("HOME", ""), ".config", "ordo", "projectrun-allow", key + ".json")


def read_json(path):
    """The parsed JSON of a regular file that is not a symlink; ValueError or OSError otherwise."""
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as f:
        if not stat.S_ISREG(os.fstat(f.fileno()).st_mode):
            raise OSError("not a regular file")
        raw = f.read()
    return json.loads(raw), raw


def write_settings(path, data, newline, mode):
    """Write data as 2-space JSON (a final newline when newline is true) to path whole: a temp file in the same folder
    with the given mode, then an atomic rename. OSError on failure, path untouched."""
    text = json.dumps(data, indent=2, ensure_ascii=False) + ("\n" if newline else "")
    fd, tmp = tempfile.mkstemp(prefix=".settings-local-", suffix=".tmp", dir=os.path.dirname(path))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            os.fchmod(f.fileno(), mode)
            f.write(text)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def cleanup(root):
    if not os.path.isabs(os.environ.get("HOME", "")):
        print("cleanup: no usable HOME (empty or relative); nothing changed", file=sys.stderr)
        return 1
    rec = record_path(root)
    if not os.path.lexists(rec):
        print("cleanup: no run allow rules recorded for %s" % root)
        return 0
    try:
        record, _ = read_json(rec)
        recorded = {"allow": record["rules"], "deny": record.get("deny", [])}
        if not all(isinstance(v, list) and all(isinstance(r, str) for r in v) for v in recorded.values()):
            raise ValueError("bad rules")
        renv = record.get("env", {})
        if not isinstance(renv, dict) or not all(isinstance(k, str) and isinstance(v, str) for k, v in renv.items()):
            raise ValueError("bad env")
    except Exception as e:
        print("cleanup: cannot read the record %s (%s); nothing changed" % (rec, type(e).__name__), file=sys.stderr)
        return 1
    settings = os.path.join(root, ".claude", "settings.local.json")
    removed = {"allow": [], "deny": []}
    removed_env = {}
    if os.path.lexists(settings):
        try:
            data, raw = read_json(settings)
        except Exception as e:
            print("cleanup: cannot read %s (%s); nothing changed" % (settings, type(e).__name__), file=sys.stderr)
            return 1
        perms = data.get("permissions") if isinstance(data, dict) else None
        for key in ("allow", "deny"):
            entries = perms.get(key) if isinstance(perms, dict) else None
            if isinstance(entries, list):
                removed[key] = [r for r in entries if r in recorded[key]]
                if removed[key]:
                    perms[key] = [r for r in entries if r not in recorded[key]]
        env = data.get("env") if isinstance(data, dict) else None
        if isinstance(env, dict):
            removed_env = {k: v for k, v in renv.items() if env.get(k) == v}
            for k in removed_env:
                del env[k]
            if removed_env and not env:
                del data["env"]
        if removed["allow"] or removed["deny"] or removed_env:
            try:
                write_settings(settings, data, raw.endswith(b"\n"), stat.S_IMODE(os.stat(settings).st_mode))
            except OSError as e:
                print("cleanup: cannot write %s (%s); nothing changed" % (settings, type(e).__name__), file=sys.stderr)
                return 1
    try:
        os.unlink(rec)
    except OSError as e:
        print("cleanup: rules removed but the record %s stays (%s)" % (rec, type(e).__name__), file=sys.stderr)
        return 1
    for r in removed["allow"]:
        print("removed: %s" % r)
    for r in removed["deny"]:
        print("removed deny: %s" % r)
    for k, v in removed_env.items():
        print("removed env: %s=%s" % (k, v))
    print("cleanup: %d run allow rule(s) and %d deny rule(s) removed from %s"
          % (len(removed["allow"]), len(removed["deny"]), settings))
    return 0


AUDIT_EVENTS = ("PreToolUse", "PostToolUse", "PostToolUseFailure", "SubagentStart", "SubagentStop")
AUDIT_COMMAND = '[ -z "$ORDO_PROJECTRUN" ] || python3 "${CLAUDE_PLUGIN_ROOT}/hooks/audit_hook.py"'  # no python without the marker


def audit_hook_problems(plugin):
    """Refusal lines when hooks.json does not register the audit hook on every event it needs."""
    try:
        with open(os.path.join(plugin, "hooks", "hooks.json"), encoding="utf-8") as f:
            hooks = json.load(f)["hooks"]
        out = []
        for ev in AUDIT_EVENTS:
            groups = [g for g in hooks.get(ev, []) if any(h.get("command") == AUDIT_COMMAND for h in g.get("hooks", []))]
            if not any(ev.startswith("Subagent") or g.get("matcher") == "*" for g in groups):
                out.append("audit hook not registered: hooks.json has no %s entry%s running hooks/audit_hook.py"
                           % (ev, "" if ev.startswith("Subagent") else " with matcher *"))
        return out
    except Exception as e:
        return ["audit hook not registered: hooks.json cannot be read (%s)" % type(e).__name__]


def genesis(root, run):
    sys.path.insert(0, HERE)
    import audit

    def refused(lines):
        for line in lines:
            print("refused: %s" % line)
        return 2

    path = audit.audit_path(run)
    if path is None:
        return refused(["no audit file: no usable HOME, or the run folder has no <YYYY-MM-DD>-<slug> name"])
    print("audit: %s" % path)
    rec = os.path.join(run, audit.CHAIN)
    if os.path.lexists(rec):  # a restart: the chain must be intact, nothing is written
        try:
            n, _ = audit.check_chain(audit.read_audit(run), audit.record(run), more=False)
        except audit.Broken as e:
            return refused(["audit chain broken: %s" % e])
        print("ok: the audit chain of this run is intact (%d lines)" % n)
        return 0
    if os.path.lexists(path):
        return refused(["an audit file %s exists but %s does not: not this launch's" % (path, rec)])
    plugin = os.path.dirname(os.path.dirname(HERE))
    problems = audit_hook_problems(plugin)
    if problems:
        return refused(problems)
    argv = ["sh", "-c", AUDIT_COMMAND]  # the registered command, as Claude Code runs it (a shell line)
    env = dict(os.environ, ORDO_PROJECTRUN=run, CLAUDE_PLUGIN_ROOT=plugin)
    try:
        subprocess.run(argv, input=b'{"hook_event_name": "ProjectRunGenesis"}', env=env, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=20)
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(fd, "rb") as f:
            st, data = os.fstat(f.fileno()), f.read()
        folder = os.lstat(os.path.dirname(path))
        line = json.loads(data) if data.count(b"\n") == 1 and data.endswith(b"\n") else None
        if not (stat.S_ISREG(st.st_mode) and stat.S_IMODE(st.st_mode) == 0o600 and stat.S_ISDIR(folder.st_mode)
                and stat.S_IMODE(folder.st_mode) == 0o700 and isinstance(line, dict) and line.get("type") == "genesis"
                and line.get("run") == run and line.get("prev") == ""):
            raise ValueError("not the genesis line of this run, or wrong modes")
    except Exception as e:
        return refused(["the audit hook did not write the genesis line (%s)" % type(e).__name__])
    try:
        fd = os.open(rec, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o644)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write("genesis %s %s\n" % (hashlib.sha256(data[:-1]).hexdigest(), os.path.basename(path)))
    except OSError as e:
        return refused(["cannot write %s (%s)" % (rec, type(e).__name__)])
    print("ok: genesis line written by the audit hook; its hash is in %s" % rec)
    return 0


def main(argv):
    if len(argv) == 4 and argv[1] == "check":
        return check(os.path.abspath(argv[2]), os.path.abspath(argv[3]))
    if len(argv) == 3 and argv[1] == "cleanup":
        return cleanup(os.path.abspath(argv[2]))
    if len(argv) == 4 and argv[1] == "genesis":
        return genesis(os.path.abspath(argv[2]), os.path.abspath(argv[3]))
    print("start_check: usage: start_check.py check <project-root> <run-folder> | cleanup <project-root> | genesis "
          "<project-root> <run-folder>", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
