#!/usr/bin/env python3
"""Start check (ordo plugin, /ordo:projectrun): may this project run start, and leftover run allow rules removed.

    python3 -I start_check.py check <project-root> <run-folder>
    python3 -I start_check.py trial <project-root> <run-folder> [--command "<test command>"] ...
        [--already-failing "<one of them>"] ... [--minutes <n>]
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
- The sandbox can be used (spec AC2): `claude sandbox status` (free, no model) names no reason against it, and the
  programs it needs are there: /usr/bin/sandbox-exec on macOS, bwrap and socat on the PATH on Linux and WSL2. A status that
  cannot be read decides nothing: the trial proves the rest.
- No managed settings file sets one of the run's own limits loose (sandbox.py LOOSENED): it would outrank them. One that
  cannot be read is refused.
- Nothing that sandbox.py refuses for this run (its header).
- PATH gives a script of the run no place to plant its own `python3` or `claude`, names that run outside the sandbox. It
  holds no relative or empty entry and no folder inside the project; no temp folder a sandboxed script can write
  (writable_folders) before the entries the two programs are found in, or as one of them (a later one cannot come first;
  yarn and bun, for example, put such folders on the PATH); and no `python3` or `claude` whose links lead through the
  project or such a folder. Symlinks are resolved. Folders the user's own settings open to the run are not looked at.
- git is 2.38 or later and the project root the top folder of its repository (land.py's needs), and the repository does
  not use git's reftable format: its HEAD file does not name the branch, so the guard could not see that the target is
  checked out.
- The target branch is checked out in no other worktree, or land.py could not move it. An entry whose folder is gone does
  not count, unless it is locked. The root itself may still stand on it here: the launch makes the run branch after the
  user's yes, and allow_rules.py add then refuses a root that has not left the target.
- The root's protected files (protected.py, and the files their symlinks lead to) are the target's: the commit checked
  out in the root against the target's, then uncommitted changes and untracked files. Ignored files, .claude/worktrees
  and an untracked .claude/settings.local.json in the root (the user's own) do not count. In a helper's worktree Claude
  Code keeps some of these files read-only, so a switch that changes them would stop halfway.

trial runs the test commands and a commit inside the run's sandbox, in a short model session (trial.py, its header). Run it
after check has passed.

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
each allow rule, `removed deny: <rule>` for each deny rule and `removed env: <key>=<value>` for each env entry taken out, and one `cleanup:` line at the end. It then
deletes the run's sandbox settings file (sandbox.py) too, also when there is no record, and prints `removed sandbox
settings: <path>` when there was one; one it cannot delete is exit 1. Neither there: nothing to do, exit 0. Exit 1, nothing changed, the
record and the sandbox settings kept: the record or settings.local.json cannot be read or parsed, is a symlink or not a regular file, or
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
run_index.py, audit.py, sandbox.py, land.py, protected.py and trial.py (same folder); check spawns `git`, `claude sandbox
status`, `getconf` (macOS) and usage_capture.py, genesis the audit hook; no network.
"""
import hashlib
import json
import os
import re
import shutil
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


def sandbox_problems(platform=sys.platform):
    """Why Claude Code's sandbox cannot be used on this machine. On macOS and Linux the status fields `available` and
    `installed` speak of Windows only."""
    needs = "a run needs macOS, Linux or WSL2"
    if platform != "darwin" and not platform.startswith("linux"):
        return ["no sandbox: this system has none that Claude Code can use: %s" % needs]
    if not shutil.which("claude"):
        return ["no sandbox: claude is not on the PATH"]
    try:
        r = subprocess.run(["claude", "sandbox", "status"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, timeout=60)
        status = json.loads(r.stdout)
    except (OSError, ValueError, subprocess.SubprocessError):
        status = None
    if isinstance(status, dict):
        why = status.get("unavailableReason")
        if why:
            return ["no sandbox: %s" % " ".join(str(why).split())]
        if status.get("supported") is False:
            return ["no sandbox: Claude Code does not support its sandbox on this system: %s" % needs]
    if platform == "darwin":
        missing = [] if os.access("/usr/bin/sandbox-exec", os.X_OK) else ["/usr/bin/sandbox-exec"]
        return ["no sandbox: %s is missing: it is a part of macOS" % m for m in missing]
    missing = [name for name in ("bwrap", "socat") if not shutil.which(name)]
    packages = ["bubblewrap" if name == "bwrap" else name for name in missing]
    return ["no sandbox: %s not found on the PATH: install %s" % (" and ".join(missing), " and ".join(packages))] if missing else []


def managed_problems(folder=None):
    """Refusal lines for managed settings that switch a limit of the run off; folder: for the tests."""
    import sandbox

    files, unreadable = sandbox.managed_files(folder or sandbox.MANAGED)
    out = []
    for path in files:
        try:
            box = (sandbox.read_access(path) or ({}, {}))[0]
        except Exception:  # nothing from the file is printed, only that it could not be read
            unreadable.append(path)
            continue
        out += ["managed settings %s set sandbox.%s to %s, which outranks the run's own limits: whoever manages this machine "
                "must take it out" % (path, k, json.dumps(v)) for k, v in sandbox.LOOSENED if box.get(k) is v]
    return out + ["managed settings unknown: %s cannot be read" % p for p in unreadable]


def writable_folders():
    """The temp folders a script can write in the run's sandbox: allowWrite of its settings, and /tmp, which macOS's
    allowWrite does not name but where Claude Code keeps a temp folder of its own."""
    import sandbox

    try:
        return [os.path.realpath("/tmp")] + sandbox.temp_folders(sys.platform)
    except OSError:  # sandbox.prepare names it
        return [os.path.realpath("/tmp")]


def path_problems(root):
    """Refusal lines when a script of the run could plant a program that runs outside the sandbox."""
    import sandbox

    fix = "take it out of PATH and start Claude Code again"
    entries, writable = os.environ.get("PATH", "").split(os.pathsep), writable_folders()
    names = ("python3", "claude")
    # the entry each program is found in; one that is not found could be planted in any of them
    used = max(next((i for i, e in enumerate(entries) if shutil.which(os.path.join(os.path.abspath(e), n))), len(entries))
               for n in names)
    out = []
    for i, entry in enumerate(entries):
        if not entry:
            out.append("PATH holds an empty entry, which means the current folder: %s" % fix)
        elif not os.path.isabs(entry):
            out.append("PATH holds the relative folder %s: %s" % (entry, fix))
        elif sandbox.reaches(entry, root):
            out.append("PATH holds %s, which lies in the project: %s" % (entry, fix))
        elif any(sandbox.reaches(entry, f) for f in writable):
            if i <= used:
                out.append("PATH holds %s, where a script of the run could put its own python3 or claude: %s" % (entry, fix))
        else:
            for p in (os.path.join(entry, n) for n in names if os.path.islink(os.path.join(entry, n))):
                into = "the project" if sandbox.reaches(p, root) else "a folder a script of the run can write" if any(
                    sandbox.reaches(p, f) for f in writable) else None
                if into:
                    out.append("PATH holds %s, which leads into %s: %s" % (p, into, fix))
    return out


def target_held(repo, root, target, run, root_too):
    """Refusal line when a worktree has the target branch checked out, the project root only with root_too; or None."""
    folder = repo.holder(target)
    here = folder and os.path.realpath(folder) == root
    if not folder or (here and not root_too):
        return None
    branch = "projectrun/" + os.path.basename(run)
    return "target branch checked out: %s in %s: %s" % (
        target, folder, "git switch -c %s %s, or git switch %s when it exists" % (branch, target, branch) if here
        else "git -C %s switch --detach" % folder)


def launch_problems(root, run):
    """Refusal lines of allow_rules.py add: by then no worktree at all may hold the target branch."""
    import land

    try:
        target = land.read_run(root, run)[1]
    except land.Failure as e:  # about the run index, not git
        return [str(e)]
    try:
        if not target:
            return ["no target branch: the project plan has no \"Target branch: <branch>\" line"]
        repo = land.Repo(root)
        repo.branch(target)
        held = target_held(repo, root, target, run, True)
        return [held] if held else []
    except land.Failure as e:
        return ["git: %s" % e]


def repo_problems(root, run):
    """Refusal lines about git's version and ref format, where the target branch is checked out, and the root's protected
    files. A plan without a target branch, or a branch that is not there, is document_problems' to name."""
    import land

    try:
        repo = land.Repo(root)
        out = []
        if repo.line("rev-parse", "--show-ref-format") == "reftable":  # a git without this format prints the option back
            out.append("git: extensions.refStorage = reftable keeps the name of the checked-out branch where the run's guard "
                       "cannot read it: remove the repository's other worktrees, then run: git refs migrate --ref-format=files")
        try:
            target = land.read_run(root, run)[1]
            old = repo.branch(target) if target else None
        except land.Failure:
            old = None
        if old is None:
            return out
        held = target_held(repo, root, target, run, False)
        out += [held] if held else []
        rows = land.changes(repo, old, "HEAD")
        try:
            land.protected_check(repo, old, "HEAD", rows)
        except land.Refused as e:
            out.append("protected files differ from %s%s: merge or change them so that both branches hold the same"
                       % (target, str(e)[len("protected"):]))
        fields = repo.git("--no-optional-locks", "status", "--porcelain", "-z", "--no-renames",
                          "--untracked-files=all", "--ignore-submodules=none")[1].decode("utf-8", "surrogateescape").split("\0")
        paths = [f[3:] for f in fields if f and not f[3:].startswith(".claude/worktrees/")
                 and f != "?? .claude/settings.local.json"]
        try:
            land.protected_check(repo, "HEAD", "HEAD", [(p,) for p in paths])
        except land.Refused as e:
            out.append("protected files not committed%s: commit them on %s, let git ignore them, or take the changes back"
                       % (str(e)[len("protected"):], target))
        return out
    except land.Failure as e:
        return ["git: %s" % e]


def check(root, run):
    sys.path.insert(0, HERE)
    import sandbox

    real = os.path.realpath(root)
    problems = (document_problems(root, run) + ignore_problems(run) + usage_problems() + trust_problems(root)
                + marker_problems(root) + sandbox_problems() + managed_problems() + sandbox.prepare(real, run)[1]
                + path_problems(real) + repo_problems(real, run))
    problems = list(dict.fromkeys(problems))  # the project plan is read by two checks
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
    sys.path.insert(0, HERE)
    import sandbox  # imports this file

    def drop_sandbox():
        """Take the run's sandbox settings file out: 0, or 1 when it cannot be deleted."""
        try:
            path = sandbox.drop(root)
        except OSError as e:
            print("cleanup: cannot remove %s (%s)" % (sandbox.settings_path(root), type(e).__name__), file=sys.stderr)
            return 1
        if path:
            print("removed sandbox settings: %s" % path)
        return 0

    if not os.path.isabs(os.environ.get("HOME", "")):
        print("cleanup: no usable HOME (empty or relative); nothing changed", file=sys.stderr)
        return 1
    rec = record_path(root)
    if not os.path.lexists(rec):
        code = drop_sandbox()
        print("cleanup: no run allow rules recorded for %s" % root)
        return code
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
    code = drop_sandbox()
    print("cleanup: %d run allow rule(s) and %d deny rule(s) removed from %s"
          % (len(removed["allow"]), len(removed["deny"]), settings))
    return code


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


def trial_args(words):
    """(commands, those named as already failing, minutes) of the trial's options, or None when they are wrong."""
    commands, known, minutes = [], [], "30"
    for name, value in zip(words[::2], words[1::2]):
        if name == "--command":
            commands.append(value)
        elif name == "--already-failing":
            known.append(value)
        elif name == "--minutes" and re.fullmatch(r"[0-9]{1,4}(\.[0-9]{1,3})?", value, re.ASCII) and float(value) > 0:
            minutes = value
        else:
            return None
    return (commands, known, minutes) if len(words) % 2 == 0 else None


def main(argv):
    if len(argv) == 4 and argv[1] == "check":
        return check(os.path.abspath(argv[2]), os.path.abspath(argv[3]))
    if len(argv) == 3 and argv[1] == "cleanup":
        return cleanup(os.path.abspath(argv[2]))
    if len(argv) == 4 and argv[1] == "genesis":
        return genesis(os.path.abspath(argv[2]), os.path.abspath(argv[3]))
    options = trial_args(argv[4:]) if len(argv) >= 4 and argv[1] == "trial" else None
    if options:
        sys.path.insert(0, HERE)
        import trial

        return trial.trial(argv[2], os.path.abspath(argv[3]), *options)
    print("start_check: usage: start_check.py check <project-root> <run-folder> | trial <project-root> <run-folder> "
          "[--command <cmd>] ... [--already-failing <cmd>] ... [--minutes <n>] | cleanup <project-root> | genesis "
          "<project-root> <run-folder>", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
