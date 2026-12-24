#!/usr/bin/env python3
"""Run allow rules (ordo plugin, /ordo:projectrun): the permission rules a project run needs, written and removed.

    python3 -I allow_rules.py list <project-root> <run-folder> [--command "<test or lint command>"] ...
    python3 -I allow_rules.py add <project-root> <run-folder> [--command "<test or lint command>"] ...
    python3 -I allow_rules.py remove <project-root>

The run marker: add also writes env.ORDO_PROJECTRUN = <R>/<run-folder> (absolute, the run folder's physical path) into
the same settings file, in the same edit as the rules. The hooks read it (guard, audit), and Claude Code puts a project
`env` value into the environment of the main session, its subagents and a session that claims an already-running spare
(probe 2026-12-21). An `ORDO_PROJECTRUN=` prefix on `claude --bg` would only work when that launch starts the daemon and
its spares would then carry it to later sessions in any project, so the launch sets none. So any session opened in
the project until remove runs under the run's guard and audit (spec assumption 21). list prints it as
`env: ORDO_PROJECTRUN=<value>`, add as `added env: ORDO_PROJECTRUN=<value>`.

The run session runs under `claude --bg --permission-mode dontAsk`: a call no allow rule covers is denied at once,
without a prompt. rules() below is the one list of what the run may do without asking; list prints it for the launch
summary, one `allow: <rule>` a line, and changes nothing. After them list prints one `existing: <rule>` line for each allow rule already in the user's own settings
(~/.claude/settings.json, <project-root>/.claude/settings.json and .claude/settings.local.json; each rule once, the
rules a run recorded as its own left out): they hold for the run as well. Those files are only read, nothing but
their permissions.allow entries is printed, and a file that cannot be read gets `existing: cannot read <path>`. <R> is the project root's physical path, <S> this folder, <P> the plugin
root (two folders up):
- Edit(/<R>/**): every file-editing tool, anywhere in the project (worktrees under <R>/.claude/worktrees included).
  Edit, not Write: Claude Code accepts Write(path) but matches nothing with it.
- Read(/<P>/**): the plugin's own files (run.md and the other files the skills name), outside the project.
- Read(/<H>/.claude/ordo/addons/**): the user's add-ons (<H> is HOME), which every skill and agent reads first.
- Bash rules for the read-only git forms (spec AC49): `git branch --show-current`, `git branch`, `git branch --list`,
  `git show`, `git grep`, `git rev-parse`, `git ls-files`, and the same forms behind `git -c core.pager=cat` (the only `-c` the
  guard passes); the guard holds their options to its closed lists.
- Bash rules for the run's helpers in <S> (audit.py with one rule per subcommand the run uses: verify, copy, view,
  blocks, session; run_files.py, the run's way to write a root file; sandbox.py verify and appeared, on this root only;
  land.py task, prepare, finish and run, on this run folder only), the git commands the run needs, `claude plugin eval`, and each --command.
- Agent, Skill, ToolSearch, PushNotification.
Of `git worktree` only `list` has a rule: in the run's sandbox a worktree made with `add` takes no commit, so helpers
work in the worktrees Claude Code makes for them (the rules for scripts under <R>/.claude/worktrees/* are for those).
`git switch` has one rule for all its forms; the guard holds the run to its own branches, --ignore-other-worktrees on an
item or task branch and --detach on one of them or on the target. Work reaches the target branch through land.py only.
No deny rules (spec AC7, AC48): a settings deny rule refuses an edit without firing any hook, so the attempt would
leave no audit line (probe 2026-12-20). The guard hook denies those edits in the run instead (guard_run.py,
run-protected: the settings files, add-ons, project skills, agents and hooks, .mcp.json, anything under a .git and
every CLAUDE.md, at any depth), so each attempt is an audit `denied` outcome and counts as a block. Records an earlier
version wrote may still list deny rules; remove and start_check.py cleanup take them out.
The guard's path check covers the file-editing tools only, not what a Bash command writes. Neither the rules nor the guard is a security
boundary (Claude Code's docs; the guard catches typed mistakes; a script the run edits or runs can do whatever the run's sandbox
lets it, sandbox.py; the audit log that hooks/audit_hook.py writes records the call, not what the script did): `Bash(git log:*)` admits every option of git log. So the guard hook (hooks/guard_bash.py,
run mode, its header has the lists) denies, whatever a rule allows: push, tag, rebase, commit --amend, a merge or
commit on the target branch, merges and switches outside the run's branches, `git worktree add` and `remove`; every git subcommand and option the run does not need (--output, -c, --git-dir,
commit -F, ...) and git outside the project; a run helper
called on another folder than the run's, on a file outside the project or on another session's transcript; `claude
plugin eval` without `--no-publish` or with options and output paths off its list; an Edit, Write or NotebookEdit of a
protected path; and any output redirection to a file outside the project (temp folders apart) or to a .git folder, a settings file, .claude/ordo or a CLAUDE.md.

A --command is a project test or lint command named in the launch summary; it becomes `Bash(<command>:*)`, which
admits any words after <command>. So only these shapes are accepted, and everything else is refused (a command of
another shape goes into a project script, and the script is named here):
- a script of the project run directly: `./scripts/test.sh`, `scripts/test.sh`. The path is relative, has a slash (no
  PATH lookup), no `..` part and only letters, digits and `._/-`, does not start with `-`, and names a regular file
  that exists now and whose physical path is inside the project root (a symlink that leaves the root is refused);
- such a script after `bash`, `sh` or `python3` (exactly these words, no path): `bash scripts/test.sh`, with only
  flags from a closed list between them, each a word of its own (bash and sh: -e -u -x; python3: -I -u);
- `python3 [flags] -m unittest` or `python3 [flags] -m pytest`, with only options from a closed list after it
  (MODULES below; the guard holds the run to the same list, since the rule itself admits any words): pytest's
  --basetemp, --junitxml, -o, -c, -p and --rootdir, which write or empty a folder anywhere or load code, are not on it.
A project script gets three rules: as typed, with its absolute path under <R> (a dev runs it so), and with
`<R>/.claude/worktrees/*/<script>` for the helpers' worktrees, written as two rules without `:*`: `Bash(<R>/.claude/worktrees/*/<script>)`
(the bare call) and `Bash(<R>/.claude/worktrees/*/<script> *)` (a call with arguments). A `*` in the middle of a rule
together with a trailing `:*` is matched as a literal prefix and never fires (probe 2026-12-21), so no rule written
here mixes the two; the other forms have no mid `*` and stay `:*`.
Words after the script or the module are its arguments (letters, digits and `._/@+=:,%~-`); a script's own arguments
are not checked, at launch or in the run. Refused, among others:
shell syntax, a leading `NAME=value`, any other first word (git, claude, sudo, env, make, node, another shell or
python, a wrapper such as caffeinate or stdbuf), any other flag or module, `-c`, `-`.
No accepted shape takes code from the command line or names another program. Each still runs code from files the run
can edit: the script, the test files, a `conftest.py`, a module in the project that python imports first (a
`unittest.py`), and whatever file or module the script's or test runner's arguments name. The file check holds at
launch only, and a relative path is read from the directory the command runs in (a worktree has its own copy). The
launch summary says so. The root and the plugin paths must be plain (letters, digits and `._/@+~-`), so every rule
matches its text exactly.

add first makes .claude/skills when it is missing (on Linux the sandbox cannot protect a missing path) and writes the run's
sandbox settings file (sandbox.py; outside the project). Then it writes the cleanup record start_check.py cleanup reads (format and path: start_check.py), listing only the
rules not already in permissions.allow, and only after that adds them at the end of that list in
<project-root>/.claude/settings.local.json (the file, `permissions` and `allow` are made when missing); every other key
and entry (the user's other `env` keys too) stays, written whole (temp file, then rename; 2-space JSON, as start_check.py cleanup writes it). The marker is recorded in the same
record (`"env": {"ORDO_PROJECTRUN": "<value>"}`). It prints `sandbox: <path>` (the launch passes
that path as `claude --settings <path>`), `added: <rule>` for each allow rule added, `added env:
ORDO_PROJECTRUN=<value>`, and one `allow_rules:` line. A run that dies after the record is written leaves
rules that `start_check.py cleanup` (Start step 1) or remove takes out.
Exit 2, `refused:` lines on stdout, nothing written: what sandbox.py refuses, and a target branch
that is checked out in the project root (the launch switches it to the run branch first) or in another worktree, is not
there or cannot be told.
Exit 1, nothing changed (no record and no sandbox settings file left, settings untouched): an `ORDO_PROJECTRUN` entry already in `env` (any value:
a stray one, or another run's; remove it), an `env` that is not an object, an existing record (a crashed run's rules not cleaned up:
run cleanup first), no usable HOME, a settings file or `.claude` folder that is a symlink or not a regular file or
folder, settings that cannot be read or parsed or whose permissions, allow or deny has the wrong type, or a failed write.
remove runs start_check.py cleanup <project-root>: the sandbox settings file goes, only the recorded rules leave, and the marker when its value is
the recorded one (a changed value stays); an `env` object left empty is dropped; the record is deleted.

Exit codes: 0 done; 1 failed, nothing changed; 2 refused or usage (a bad path, run folder or --command; nothing
written). Standard library plus start_check.py and sandbox.py (same folder; add runs the `git` and `getconf` calls of the
latter); no network.
"""
import json
import os
import re
import sys

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_check  # noqa: E402

PLAIN = re.compile(r"/[A-Za-z0-9._/@+~-]*", re.ASCII)
WORD = r"[A-Za-z0-9._/@+=:,%~-]+"
COMMAND = re.compile(r"%s(?: %s)*" % (WORD, WORD), re.ASCII)
FOLDER = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9][a-z0-9-]*", re.ASCII)
SCRIPT = re.compile(r"[A-Za-z0-9._/-]+", re.ASCII)
FLAGS = {"bash": ("-e", "-u", "-x"), "sh": ("-e", "-u", "-x"), "python3": ("-I", "-u")}  # no argument, run no code
# python3 -m <module>: the options that may follow, as hooks/guard_run.py RUN_TEST holds them for the run (keep the two
# in step): (no value, one value as the next word or after `=`, pattern of stuck forms). Not here on purpose: pytest's
# --basetemp (it empties that folder), --junitxml, --log-file, -o, -c, -p, --rootdir, --confcutdir.
MODULES = {
    "pytest": ("-q -qq -v -vv -x -s -l --lf --ff --co --collect-only --no-header --no-summary --color".split(),
               "-k -m -n --maxfail --durations --tb --color".split(), re.compile(r"-r[A-Za-z]+")),
    "unittest": ("-v --verbose -q --quiet -f --failfast -b --buffer -c --catch --locals".split(),
                 "-k -s --start-directory -p --pattern -t --top-level-directory --durations".split(), None),
}
HELPERS = ("decision_log.py", "run_files.py", "run_index.py", "secret_scan.py", "transcript_archive.py")
AUDIT = ("verify", "copy", "view", "blocks", "session")  # audit.py: one rule per subcommand the run uses (path is the launch's)
GIT = ("git add:*", "git commit:*", "git merge --no-ff:*", "git merge --abort", "git worktree list", "git switch:*",
       "git checkout:*", "git status:*", "git diff:*", "git log:*",
       "git branch --show-current", "git branch", "git branch --list:*", "git show:*", "git grep:*",
       "git rev-parse:*", "git ls-files:*")  # the last seven: the read-only forms (spec AC49), the guard holds their options to its list
# the same read-only forms behind the one global option `-c core.pager=cat` (a dev or reviewer sets it so git never pages);
# no `*` before the trailing `:*`
PAGER = tuple("git -c core.pager=cat " + f for f in (
    "status:*", "diff:*", "log:*", "show:*", "grep:*", "rev-parse:*", "ls-files:*", "branch --show-current", "branch",
    "branch --list:*"))
LAND = ("task", "prepare", "finish", "run")  # land.py: one rule per subcommand, each on this run folder only
TOOLS = ("Agent", "Skill", "ToolSearch", "PushNotification")


class Refused(Exception):
    pass


def script_ok(path, root):
    """True when path names a script of the project: relative, with a slash, no `..`, a regular file inside root."""
    if not SCRIPT.fullmatch(path) or path.startswith(("/", "-")) or "/" not in path or ".." in path.split("/"):
        return False
    real = os.path.realpath(os.path.join(root, path))
    return real.startswith(root + os.sep) and os.path.isfile(real)


def command_ok(cmd, root):
    """True when cmd has one of the accepted shapes (module docstring); root is the project root's physical path."""
    if not COMMAND.fullmatch(cmd):
        return False
    words = cmd.split(" ")
    flags = FLAGS.get(words[0])
    if flags is None:
        return script_ok(words[0], root)
    i = 1
    while i < len(words) and words[i] in flags:
        i += 1
    if i == len(words):
        return False
    if words[0] == "python3" and words[i] == "-m":
        return i + 1 < len(words) and words[i + 1] in MODULES and module_args_ok(words[i + 2:], *MODULES[words[i + 1]])
    return script_ok(words[i], root)


def module_args_ok(words, flags, valued, stuck):
    """True when every option among the words after `-m <module>` is on that module's closed list."""
    i = 0
    while i < len(words):
        w = words[i]
        if w == "--":
            return True
        if w in valued:
            i += 1
            if i == len(words):
                return False
        elif w.startswith("-") and w != "-" and not (
                w in flags or ("=" in w and w.split("=")[0] in valued) or (stuck and stuck.fullmatch(w))):
            return False
        i += 1
    return True


def path_forms(cmd, root):
    """The Bash rules of one --command: as typed, then, for a project script, the same command with the script as an
    absolute path under the root (both `:*`) and as a path in any helper's worktree (two rules, bare and ` *`, never a mid
    `*` with `:*`: Claude Code reads that as a literal prefix). A Bash rule is a prefix match of the command text, so
    `Bash(./scripts/test.sh:*)` does not cover a dev who runs <worktree>/scripts/test.sh. Commands that run no script
    (python3 -m) have one form."""
    words = cmd.split(" ")
    k = 0  # index of the script word
    if words[0] in FLAGS:
        k = 1
        while words[k] in FLAGS[words[0]]:
            k += 1
        if words[k] == "-m":
            return ["Bash(%s:*)" % cmd]
    rel = words[k][2:] if words[k].startswith("./") else words[k]
    def form(path):
        return " ".join(words[:k] + [path] + words[k + 1:])

    wt = form("%s/.claude/worktrees/*/%s" % (root, rel))
    return ["Bash(%s:*)" % cmd, "Bash(%s:*)" % form("%s/%s" % (root, rel)), "Bash(%s)" % wt, "Bash(%s *)" % wt]


def existing(root):
    """`existing:` lines for the launch summary: the allow rules already in the user's own settings (~/.claude/
    settings.json, <root>/.claude/settings.json, <root>/.claude/settings.local.json), each once, without the rules
    the run recorded as its own. They hold for the run too. Read only: nothing but the permissions.allow entries is
    printed, no file is changed; a file that cannot be read or has the wrong shape gets one `cannot read` line."""
    try:
        own = set(start_check.read_json(start_check.record_path(root))[0]["rules"])
    except Exception:
        own = set()
    local = os.path.join(root, ".claude", "settings.local.json")
    out, seen = [], set()
    for path in (os.path.join(os.environ.get("HOME", ""), ".claude", "settings.json"),
                 os.path.join(root, ".claude", "settings.json"), local):
        if not os.path.isabs(path) or not os.path.lexists(path):
            continue
        try:
            with open(path, encoding="utf-8") as f:
                allow = json.load(f).get("permissions", {}).get("allow", [])
            if not isinstance(allow, list):
                raise ValueError("allow is not a list")
        except Exception:
            out.append("existing: cannot read %s" % path)
            continue
        for r in allow:
            if isinstance(r, str) and r not in seen and not (path == local and r in own):
                seen.add(r)
                out.append("existing: %s" % r)
    return out


def rules(root, run, commands):
    """The allow rules of the run for this project, in a fixed order. Refused on a bad path, run folder or
    command."""
    r = os.path.realpath(root)
    plugin = os.path.dirname(os.path.dirname(HERE))
    for path, what in ((r, "project root"), (HERE, "skill folder"), (plugin, "plugin folder")):
        if not PLAIN.fullmatch(path) or path == "/":
            raise Refused("the %s path %s is not plain (letters, digits and ._/@+~- only)" % (what, path))
    name = os.path.basename(os.path.normpath(run))
    if not FOLDER.fullmatch(name) or os.path.realpath(run) != os.path.join(r, "docs", "projectruns", name) \
            or not os.path.isdir(run):
        raise Refused("the run folder must be an existing <project-root>/docs/projectruns/<YYYY-MM-DD>-<slug>")
    for c in commands:
        if not command_ok(c, r):
            raise Refused("--command %r is refused: only a script of the project (a relative path with a slash, the "
                          "file exists) run directly or after bash, sh or python3, or python3 -m unittest or pytest; "
                          "put any other command in a project script" % c)
    home = os.environ.get("HOME", "")
    if os.path.isabs(home) and not PLAIN.fullmatch(home):
        raise Refused("the home path %s is not plain (letters, digits and ._/@+~- only)" % home)
    out = ["Edit(/%s/**)" % r, "Read(/%s/**)" % plugin]
    if os.path.isabs(home):  # the user's add-ons: every skill and agent reads them first; an unusable HOME fails add
        out.append("Read(/%s/.claude/ordo/addons/**)" % home.rstrip("/"))
    out += ["Bash(python3 -I %s/%s:*)" % (HERE, h) for h in HELPERS]
    out += ["Bash(python3 -I %s/audit.py %s:*)" % (HERE, s) for s in AUDIT]
    out += ["Bash(python3 -I %s/sandbox.py %s %s)" % (HERE, s, r) for s in ("verify", "appeared")]
    out += ["Bash(python3 -I %s/land.py %s %s:*)" % (HERE, s, os.path.join(r, "docs", "projectruns", name)) for s in LAND]
    out += ["Bash(env -u ORDO_USAGE_NOW python3 -I %s/usage_capture.py read)" % HERE,
            "Bash(python3 -I %s/allow_rules.py remove %s)" % (HERE, r)]
    out += ["Bash(%s)" % g for g in GIT + PAGER]
    out += ["Bash(claude plugin eval:*)"]
    for c in commands:
        out += [f for f in path_forms(c, r) if f not in out]
    return out + list(TOOLS)


def write_record(path, new, marker):
    folder = os.path.dirname(path)
    os.makedirs(folder, mode=0o700, exist_ok=True)
    if os.path.islink(folder):
        raise OSError("the record folder is a symlink")
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump({"rules": new, "env": {start_check.MARKER: marker}}, f, indent=2)
            f.write("\n")
    except BaseException:
        os.unlink(path)
        raise


def add(root, run, all_rules, marker):
    import sandbox  # imports this file

    def failed(why):
        print("allow_rules: %s; nothing changed" % why, file=sys.stderr)
        return 1

    made = []  # the folders made here

    def undo(record=False):
        """Take back what was written before a failure."""
        for take, path in [(os.unlink, rec)] * record + [(os.rmdir, f) for f in reversed(made)]:
            try:
                take(path)
            except OSError:
                pass
        try:
            sandbox.drop(root)
        except OSError:
            pass

    if not os.path.isabs(os.environ.get("HOME", "")):
        return failed("no usable HOME (empty or relative)")
    rec = start_check.record_path(root)
    if os.path.lexists(rec):
        return failed("a record of earlier run rules exists (%s): run start_check.py cleanup first" % rec)
    folder = os.path.join(root, ".claude")
    settings = os.path.join(folder, "settings.local.json")
    if os.path.lexists(folder) and (os.path.islink(folder) or not os.path.isdir(folder)):
        return failed("%s is a symlink or not a folder" % folder)
    data, newline, mode = {}, True, 0o600
    if os.path.lexists(settings):
        try:
            data, raw = start_check.read_json(settings)
            newline, mode = raw.endswith(b"\n"), start_check.stat.S_IMODE(os.stat(settings).st_mode)
        except Exception as e:
            return failed("cannot read %s (%s)" % (settings, type(e).__name__))
    perms = data.get("permissions", {}) if isinstance(data, dict) else None
    allow = perms.get("allow", []) if isinstance(perms, dict) else None
    deny = perms.get("deny", []) if isinstance(perms, dict) else None
    if not isinstance(allow, list) or not isinstance(deny, list):
        return failed("%s: the top level, permissions, permissions.allow or permissions.deny has the wrong type"
                      % settings)
    env = data.get("env", {})
    if not isinstance(env, dict):
        return failed("%s: env has the wrong type" % settings)
    if start_check.MARKER in env:
        return failed("%s already holds an env.%s entry (a stray one or another run's): remove that entry first"
                      % (settings, start_check.MARKER))
    problems = start_check.launch_problems(root, run)
    if problems:
        return sandbox.refuse(problems)
    new = [r for r in all_rules if r not in allow]
    try:
        for f in (folder, os.path.join(folder, "skills")):
            if not os.path.isdir(f):
                os.mkdir(f)
                made.append(f)
        box, problems = sandbox.make(root, run)
    except OSError as e:
        undo()
        return failed("cannot write the sandbox settings or .claude/skills (%s)" % (e.strerror or e))
    if problems:
        undo()
        return sandbox.refuse(problems)
    try:
        write_record(rec, new, marker)
    except OSError as e:
        undo()
        return failed("cannot write the record %s (%s)" % (rec, type(e).__name__))
    try:
        sandbox.draft(root, run, box)
        data.setdefault("permissions", {})["allow"] = allow + new
        data["env"] = dict(env, **{start_check.MARKER: marker})
        start_check.write_settings(settings, data, newline, mode)
    except OSError as e:
        undo(record=True)
        return failed("cannot write %s (%s)" % (settings, type(e).__name__))
    try:
        sandbox.keep(root)
    except OSError as e:
        start_check.cleanup(root)
        return failed("cannot write the launch record (%s)" % type(e).__name__)
    print("sandbox: %s" % sandbox.settings_path(root))
    for r in new:
        print("added: %s" % r)
    print("added env: %s=%s" % (start_check.MARKER, marker))
    print("allow_rules: %d run allow rule(s) added to %s" % (len(new), settings))
    return 0


def main(argv):
    if len(argv) == 3 and argv[1] == "remove":
        return start_check.cleanup(os.path.abspath(argv[2]))
    if len(argv) >= 4 and argv[1] in ("list", "add") and len(argv) % 2 == 0 \
            and all(a == "--command" for a in argv[4::2]):
        root = os.path.realpath(argv[2])
        try:
            found = rules(root, os.path.abspath(argv[3]), argv[5::2])
        except Refused as e:
            print("allow_rules: refused, %s; nothing written" % e, file=sys.stderr)
            return 2
        marker = os.path.join(root, "docs", "projectruns", os.path.basename(os.path.normpath(argv[3])))
        if argv[1] == "list":
            print("\n".join(["allow: " + r for r in found] + ["env: %s=%s" % (start_check.MARKER, marker)]
                            + existing(root)))
            return 0
        return add(root, os.path.abspath(argv[3]), found, marker)
    print("allow_rules: usage: allow_rules.py list|add <project-root> <run-folder> [--command <cmd>] ..."
          " | remove <project-root>", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
