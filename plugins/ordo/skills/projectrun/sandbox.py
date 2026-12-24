#!/usr/bin/env python3
"""Run sandbox (ordo plugin, /ordo:projectrun): the Claude Code sandbox settings of one run, written, listed, checked.

    python3 -I sandbox.py write <project-root> <run-folder>
    python3 -I sandbox.py list <project-root> <run-folder>
    python3 -I sandbox.py verify <project-root>
    python3 -I sandbox.py appeared <project-root>
    python3 -I sandbox.py remove <project-root>

write makes the settings file the launch passes with `claude --settings`, outside the project so the run cannot change it:
    ~/.config/ordo/projectrun-sandbox/<key>.json    (<key> as in start_check.py's record; folder 700, file 600)
It replaces an earlier one whole (temp file, then rename; a symlink there is replaced, never followed) and prints
`sandbox: <path>`. The content: the sandbox on, required, with no way out for a single command, and
- outside it only the exact rule removal, and `claude plugin eval *` when <run-folder>/evals/ holds a `*-plan.md` with a
  line that starts `Shown to the user: prepare phase,`;
- allowWrite, for mktemp and the like (the sandbox engine denies every write it is not told to allow): the user's temp
  folder on macOS; on Linux /tmp, and the temp folder in use when that is another one;
- denyWrite: the protected files. The standard places in the root, there or not; config and hooks of the project's git
  folder (never all of it: commits need it), of each nested .git folder and of each submodule's under modules/, and each
  `.git` file; and every CLAUDE.md, .mcp.json, .claude/settings*.json and .claude/{skills,agents,hooks,ordo,commands}
  found at any depth, in any letter case, outside <root>/.claude/worktrees and any .git folder. A symlink is denied with
  its target and every symlink on the way, one inside a protected folder or its target too; a folder that cannot be
  listed is denied whole. Also the files in the project that one of those git configs, or the user's own, includes
  (include.path, includeIf.<condition>.path, whatever the condition; nested ones too);
- network: the hosts of the project plan and nothing else, and direct local connections only with local access on.
worktree.baseRef "head" starts the helpers' worktrees at the root's current commit.
Beside it write leaves the launch record <key>.launch.json (allow_rules.py add, the launch, stores the same): the run
folder, network entries, local access, the commands that run outside, and the relative path of each protected file there
now (as `appeared` finds them; .claude/settings.local.json always, the launch makes it). remove keeps it, the next
launch replaces it.

The project plan (the run index names it, as start_check.py reads it) may hold one line of each, outside a code fence:
    Sandbox network: none | <entry>, <entry>, ...    an entry: <host>[:<port>], *.<host>[:<port>] or localhost:<port>
    Sandbox local access: on | off
A list mark, backticks and a final period are allowed. No line means none and off. Anything that looks like such a line
and is not one is refused, never skipped.

list changes nothing and prints, for the launch summary: `network: none` or one `network: <entry>` per entry; `local
access: on|off`; `outside: <command>` per command that runs outside the sandbox; `evals: unprotected` when the eval
exception is there; then what the user's settings add (settings.json in CLAUDE_CONFIG_DIR, or in ~/.claude, the
project's settings.json and settings.local.json, the managed settings files): `widens: <file>: <key>: <value>` for each
entry of WIDENS below, each masked credential (its path or variable name and the hosts that get the real value), each
Edit, Write, NotebookEdit, WebFetch and WebFetch(domain:) allow rule and each additional directory; `unknown: <file>: <sandbox key>` for a sandbox
key this script does not know; `widens: cannot read <file>`. False and empty values are left out and nothing else of
these files is printed. ` (ignored by Claude Code)` ends the lines of project files whose entry does not count, because
the run's settings set allowUnsandboxedCommands to false (code.claude.com/docs/en/sandbox-admin-config, "Limit how a
repository can loosen Bash sandboxing"); allowRead entries still count, allow rules do for their tool, and so may the undocumented network keys. Managed
settings outrank the run's file: one that switches the sandbox, its requirement or its strict mode off is listed as well.
Managed settings delivered another way (claude.ai, a macOS profile) are not read. Last, when a launch record of the same
run folder says something else: `changed since the last launch: <network|local access|outside>: <old> -> <new>` (a list
with commas, or none), or `changed since the last launch: unknown: the launch record cannot be read`.

verify asks whether this very process is sandboxed, by trying what the sandbox must block: a new file in HOME and one in
<project-root>/.claude/skills. `ok: sandboxed` (exit 0) only when a permission error stops both; else `not sandboxed:
<why>` (exit 1). Run it from inside the project: the current folder must be writable, or a read-only disk would look like
a sandbox. A folder that its owner, mode or file flags already close proves nothing, nor does a HOME in a temp folder.
Whatever could be created is removed again.

appeared prints `appeared: <path>` for each protected file (protected.py, at any depth; a nested .git folder is one path,
and a .claude that is a file or symlink counts) outside <root>/.claude/worktrees and <root>/.git that the launch record
does not name, or `appeared: none`. Exit 1 when it cannot tell, with a `cannot tell: <why>` line after those it found.

remove deletes the settings file: `removed sandbox settings: <path>` or `no sandbox settings`. allow_rules.py and
start_check.py use make, draft, keep and drop.

Exit codes: 0 done; 1 failed (nothing changed), not sandboxed or cannot tell; 2 refused, one `refused: <problem>` line each on stdout
(write and list refuse the same; among them a git folder with extensions.worktreeConfig on and a git include that
names a missing file in the project), or usage. Standard library plus allow_rules.py, protected.py, run_index.py and
start_check.py (same folder); write and list spawn `getconf` on macOS and `git` (rev-parse, config); no network.
"""
import errno
import fnmatch
import json
import os
import re
import secrets
import stat
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import allow_rules  # noqa: E402
import run_index  # noqa: E402
import start_check  # noqa: E402
from protected import is_protected  # noqa: E402

ROOT_PLACES = ("CLAUDE.md", ".mcp.json", ".claude/settings.json", ".claude/settings.local.json", ".claude/skills",
               ".claude/agents", ".claude/hooks", ".claude/ordo", ".claude/commands")
NETWORK = "Sandbox network"
LOCAL = "Sandbox local access"
SETTING = re.compile(r"[-*]?\s*(%s|%s):\s*(.*?)\s*" % (NETWORK, LOCAL))
# the same words behind other marks, in other letter case or spacing: refused, never read past
LOOSE = re.compile(r"[\s>|#+\-*_`0-9.()]*sandbox\s+(network|local\s+access)[\s*_`]*:.*", re.IGNORECASE)
FENCE = re.compile(r"([\s>]*(?:(?:[-*+]|[0-9]+[.)])\s+)*)(`{3,}|~{3,})(.*)")  # behind quote and list marks too
HOST = re.compile(r"(?:\*\.)?(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)*[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", re.ASCII)
NUMBER = re.compile(r"[0-9]+|0x[0-9a-f]*", re.ASCII)  # a last label like this makes the whole name an IP address
SHOWN = "Shown to the user: prepare phase,"
EVALS = "claude plugin eval *"
MANAGED = {"darwin": "/Library/Application Support/ClaudeCode"}.get(sys.platform, "/etc/claude-code")
# the settings that widen a sandbox, as `list` prints them; false and empty values widen nothing
WIDENS = ("filesystem.allowWrite", "filesystem.allowRead", "filesystem.disabled", "network.allowedDomains",
          "network.allowUnixSockets", "network.allowAllUnixSockets", "network.allowLocalBinding", "network.allowMachLookup",
          "network.httpProxyPort", "network.socksProxyPort", "network.allowLocalPorts", "network.allow",
          "network.trustGitOverSsh", "network.covers", "excludedCommands", "ignoreViolations",
          "enableWeakerNestedSandbox", "enableWeakerNetworkIsolation", "allowNestedUserNamespaces", "allowNewRepositories",
          "allowAppleEvents", "credentials.preset", "credentials.allowPlaintextInject")
# credential entries: with "mode": "mask" the real value goes to their injectHosts; (key, the field that names it)
MASKED = (("credentials.files", "path"), ("credentials.envVars", "name"))
# known, and widening nothing. `ripgrep` is left out on purpose: it names a program the sandbox runs, so it is shown
NEUTRAL = ("enabled", "failIfUnavailable", "autoAllowBashIfSandboxed", "allowUnsandboxedCommands", "bwrapPath", "socatPath",
           "filesystem.denyWrite", "filesystem.denyRead", "filesystem.ask", "filesystem.allowManagedReadPathsOnly",
           "network.deniedDomains", "network.strictAllowlist", "network.allowManagedDomainsOnly", "network.tlsTerminate",
           "network.ask", "network.deny", "credentials.files", "credentials.envVars", "credentials.awsPairs",
           "credentials.sigv4")
GROUPS = ("filesystem", "network", "credentials")
# read from user and managed settings only, so ignored in a project file whatever else is set
NEVER_PROJECT = ("filesystem.disabled", "allowNestedUserNamespaces", "allowNewRepositories", "allowAppleEvents",
                 "credentials.preset", "credentials.allowPlaintextInject", "credentials.files", "credentials.envVars")
# in a project file these count, or nothing says that they do not (the last four are in no public reference)
COUNTS_IN_PROJECT = ("filesystem.allowRead", "network.allowLocalPorts", "network.allow", "network.trustGitOverSsh",
                     "network.covers")
# the run's own limits a managed file (it outranks --settings) switches off with these values
LOOSENED = (("enabled", False), ("failIfUnavailable", False), ("allowUnsandboxedCommands", True))
RULE = re.compile(r"(?:Edit|Write|NotebookEdit)(?:\(.*\))?|WebFetch(?:\(domain:.*\))?", re.DOTALL)
IGNORED = " (ignored by Claude Code)"
CHANGED = "changed since the last launch: "


def settings_path(root):
    """The run's sandbox settings file: the key of start_check.record_path, in the folder beside that record's."""
    rec = start_check.record_path(root)
    return os.path.join(os.path.dirname(os.path.dirname(rec)), "projectrun-sandbox", os.path.basename(rec))


def launch_path(root):
    """The launch record, beside the settings file."""
    return settings_path(root)[:-len(".json")] + ".launch.json"


def inside(path, folder):
    return path == folder or path.startswith(folder.rstrip("/") + "/")


def steps(path):
    """(links, physical path) of an absolute path: every symlink met on the way, folder components too, one link at a
    time and each by its physical place. A circle of links ends after 100 of them."""
    links, cur, todo = [], "/", path.split("/")[::-1]
    while todo:
        part = todo.pop()
        if part == "..":
            cur = os.path.dirname(cur)
        elif part not in ("", "."):
            place = os.path.join(cur, part)
            if os.path.islink(place) and len(links) < 100:
                links.append(place)
                target = os.readlink(place)
                cur = "/" if target.startswith("/") else cur
                todo += target.split("/")[::-1]
            else:
                cur = place
    return links, cur


def within(path, folder):
    """True when this physical path is the folder or lies in it, in whatever spelling the disk accepts (letter case)."""
    top = os.lstat(folder)
    while True:
        try:
            if os.path.samestat(os.lstat(path), top):
                return True
        except OSError:
            pass  # not there: its parent may be
        if path == "/":
            return False
        path = os.path.dirname(path)


def reaches(path, folder):
    """True when a path, or a symlink on its way, lies in the folder."""
    links, real = steps(path)
    return any(within(p, folder) for p in links + [real])


def ask_git(*args):
    """Run git without the environment's GIT_ settings; OSError when it does not answer."""
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    try:
        return subprocess.run(["git"] + list(args), env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, timeout=20)
    except subprocess.SubprocessError:
        raise OSError("git did not answer")


def user_temp():
    """The physical path of macOS's per-user temp folder; OSError when it cannot be found."""
    try:
        r = subprocess.run(["/usr/bin/getconf", "DARWIN_USER_TEMP_DIR"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, timeout=20)
    except subprocess.SubprocessError:
        raise OSError("getconf failed")
    path = os.fsdecode(r.stdout).rstrip("\n")
    if r.returncode or not os.path.isabs(path) or not os.path.isdir(path):
        raise OSError("getconf names no temp folder")
    return os.path.realpath(path)


def temp_folders(platform):
    """allowWrite: the folders mktemp and tempfile use, at least one."""
    if platform == "darwin":
        return [user_temp()]
    temp, slash = os.path.realpath(tempfile.gettempdir()), os.path.realpath("/tmp")
    if temp == slash:
        return [slash]
    if inside(os.path.realpath(os.environ.get("HOME", "")), temp):
        raise OSError("the temp folder %s holds the home folder: set TMPDIR to another one" % temp)
    return [slash, temp]


def git_folder(root):
    """The physical git folder of the project (a linked worktree's: its repository's). OSError when it cannot be told."""
    dot = os.path.join(root, ".git")
    if os.path.islink(dot):
        raise OSError("%s is a symlink" % dot)
    if os.path.isdir(dot):
        return dot
    r = ask_git("-C", root, "rev-parse", "--git-common-dir")
    folder = os.path.realpath(os.path.join(root, os.fsdecode(r.stdout).rstrip("\n")))
    if r.returncode or not r.stdout.strip() or not os.path.isdir(folder):
        raise OSError("%s is in no git repository git can read" % root)
    return folder


def worktree_config_problem(folder):
    """Refusal line when this git folder has extensions.worktreeConfig on: each worktree then has a config.worktree of its
    own, which a script could write to name hooks that git runs outside the sandbox. `git config --file` reads that one
    file as git does for this setting (no includes) and starts no configured program."""
    path = os.path.join(folder, "config")
    if not os.path.lexists(path):
        return None
    try:
        r = ask_git("-C", "/", "config", "--file", path, "--type=bool", "--get", "extensions.worktreeConfig")
        if r.returncode == 1 or (r.returncode == 0 and r.stdout == b"false\n"):
            return None
        if r.returncode == 0:
            return "%s has extensions.worktreeConfig on, so a run could set git hooks through a config.worktree file" % path
    except OSError:
        pass
    return "%s: git cannot read extensions.worktreeConfig in it" % path


def user_git_files(root):
    """The user's own git config files, those the environment names included."""
    home = os.environ.get("HOME", "")
    if not os.path.isabs(home):
        return []
    named = os.environ.get("GIT_CONFIG_GLOBAL", "")
    out = [os.path.join(root, named)] if named else []
    xdg = os.path.join(root, os.environ.get("XDG_CONFIG_HOME") or os.path.join(home, ".config"))
    return out + [os.path.join(home, ".gitconfig"), os.path.join(xdg, "git", "config")]


def git_includes(path):
    """[(setting name, included path)] of one git config file, whatever the conditions say; a path git cannot resolve is
    None. The condition stays out of the name: it may hold a url. `git config --file` starts no configured program.
    OSError when git cannot read the file."""
    r = ask_git("-C", "/", "config", "--file", path, "--no-includes", "--null", "--get-regexp", r"^include(if\..*)?\.path$")
    if r.returncode not in (0, 1) or not os.access(path, os.R_OK):
        raise OSError("git cannot read it")
    out = []
    for item in os.fsdecode(r.stdout).split("\0")[:-1]:
        key, _, value = item.partition("\n")
        if value.startswith(("~", "%(prefix)")):
            r = ask_git("-C", "/", "-c", "ordo.path=" + value, "config", "--type=path", "--get", "ordo.path")
            value = os.fsdecode(r.stdout)[:-1]
            value = value if os.path.isabs(value) else None
        elif not os.path.isabs(value):
            value = os.path.join(os.path.dirname(path), value)
        out.append(("include.path" if key == "include.path" else "includeIf.<condition>.path", value))
    return out


def protected(name, in_claude):
    """True for a protected name in a folder (in_claude: a `.claude` folder), in any letter case, as the guard reads it."""
    name = name.lower()
    return name in ("claude.md", ".mcp.json") or (in_claude and (
        name in ("skills", "agents", "hooks", "ordo", "commands") or fnmatch.fnmatchcase(name, "settings*.json")))


def deny_paths(root):
    """(paths, problems) for denyWrite: the root places, there or not, every protected file or folder found outside
    <root>/.claude/worktrees and any .git folder, of each git folder its config and hooks, there or not, and the files in
    the project that a git config includes. A folder is one entry. Symlinks: see tree(); other symlinked folders are not
    walked."""
    claude = os.path.join(root, ".claude")
    if os.path.islink(claude):
        return [], ["%s is a symlink" % claude]
    try:
        git = git_folder(root)
    except OSError as e:
        return [], ["git folder unknown: %s" % e]
    worktrees = os.path.join(claude, "worktrees")
    out, problems, walked, read = {}, [], set(), set()

    def refuse_once(why):
        if why not in problems:
            problems.append(why)

    def add(path, target):
        """Deny one path; target: where it leads, which must not hold what the run has to write."""
        if inside(worktrees, target) or inside(git, target):
            refuse_once("%s cannot be write-protected: %s holds the worktrees or the git folder" % (path, target))
        else:
            out[path] = True

    def tree(path):
        """Deny what a protected path leads to, with every symlink of the project on the way, and the same for every
        symlink inside it when it is a folder. A symlink outside the project is out of the run's reach."""
        todo = [path]
        while todo:
            links, real = steps(todo.pop())
            for link in links:
                if within(os.path.dirname(link), root):
                    add(link, os.path.realpath(link))
            add(real, real)
            if real in walked or real not in out:
                continue
            walked.add(real)
            for folder, dirs, files in os.walk(real, onerror=unreadable):
                todo += [p for p in (os.path.join(folder, n) for n in dirs + files) if os.path.islink(p)]

    def unreadable(e):
        """A folder that cannot be listed may hold a protected file: deny all of it (gone, or not a folder: nothing)."""
        if not isinstance(e, (FileNotFoundError, NotADirectoryError)):
            tree(e.filename)

    def git_file(path, where=None):
        """Follow a git config file's includes; where: what names this file, None for a config that is denied already.
        A file in the project is denied. One that is missing there is refused: a write block on it may have no effect."""
        if where and reaches(path, root):
            if not os.path.isfile(path):
                refuse_once("%s leads to a file inside the project that is not there: make the file or take the setting "
                            "out" % where)
                return
            tree(path)
        path = os.path.join(steps(os.path.dirname(path))[1], os.path.basename(path))  # one spelling, so circles end
        if path in read or not os.path.isfile(path):
            return
        read.add(path)
        try:
            found = git_includes(path)
        except OSError:
            refuse_once("%s: git cannot read the files it includes" % path)
            return
        for name, target in found:
            if target is None:
                refuse_once("%s: %s cannot be resolved, so the file may lie inside the project" % (path, name))
            else:
                git_file(target, "%s: %s" % (path, name))

    for p in ROOT_PLACES:
        tree(os.path.join(root, p))

    def git_dir(folder):
        """The config and hooks of a git folder and of every submodule's git folder under its modules/."""
        for place in ("config", "hooks"):
            tree(os.path.join(folder, place))
        problem = worktree_config_problem(folder)
        if problem:
            problems.append(problem)
        git_file(os.path.join(folder, "config"))
        for sub, dirs, files in os.walk(os.path.join(folder, "modules"), onerror=unreadable):
            if "HEAD" in files or "config" in files:
                git_dir(sub)
                dirs[:] = []

    git_dir(git)
    for p in user_git_files(root):
        git_file(p, p)
    for folder, dirs, files in os.walk(root, onerror=unreadable):
        in_claude = os.path.basename(folder).lower() == ".claude"
        walk = []
        for name in sorted(dirs + files):
            path = os.path.join(folder, name)
            if path == worktrees:
                continue
            if name.lower() == ".git":
                if not os.path.isdir(path):  # the file of a linked worktree or submodule, naming its git folder
                    tree(path)
                elif os.path.islink(path):
                    problems.append("%s is a symlink to a git folder" % path)
                elif folder != root:
                    git_dir(path)
                continue
            if protected(name, in_claude) or (name.lower() == ".claude" and os.path.islink(path)):
                tree(path)
            else:
                walk.append(name)
        dirs[:] = [d for d in dirs if d in walk]
    for p in out:
        try:
            p.encode("utf-8")
        except UnicodeEncodeError:
            problems.append("a protected path is not UTF-8: %s" % ascii(p))
    return list(out), problems


def entry_problem(entry):
    """Why this entry of the network line (lower case) is refused; None when it is a host name, with or without a port,
    or localhost:<port>."""
    if not entry:
        return "empty"
    if entry == "none":
        return "none stands alone"
    if entry == "*":
        return "it would open every website"
    if "://" in entry:
        return "a URL, give the host name only"
    if "/" in entry:
        return "a path, give the host name only"
    host, colon, port = entry.partition(":")
    if entry.startswith("[") or ":" in port or NUMBER.fullmatch(host.rpartition(".")[2]):
        return "an IP address, give a host name (a local service: localhost:<port>)"
    if (host == "localhost" and not colon) or host.endswith(".localhost"):
        return "localhost needs a port, as localhost:<port>"
    if len(host) > 253 or not HOST.fullmatch(host) or (colon and not re.fullmatch(r"[0-9]+", port, re.ASCII)):
        return "not a host name, *.<host name> or <host name>:<port>"
    if colon and not (len(port) <= 5 and port[0] != "0" and int(port) <= 65535):
        return "port out of range"
    return None


def plan_access(text, plan):
    """(allowed domains, local access on, problems) from the project plan's `Sandbox network:` and `Sandbox local
    access:` lines; no line means none and off."""
    found, problems, fence = {}, [], None
    for n, line in enumerate(text.split("\n"), 1):
        mark = FENCE.fullmatch(line.rstrip())
        if mark and fence is None and not (mark.group(2)[0] == "`" and "`" in mark.group(3)):
            fence = mark.group(2)
            continue
        if mark and fence and not mark.group(1).strip(" \t>") and mark.group(2).startswith(fence) and not mark.group(3):
            fence = None
            continue
        if not LOOSE.fullmatch(line):
            continue
        at = "%s line %d" % (plan, n)
        m = SETTING.fullmatch(line)
        if fence:
            problems.append("%s: a sandbox setting inside a code fence: write it outside, or take it out" % at)
        elif not m:
            problems.append("%s: write it as \"%s: <list or none>\" or \"%s: on|off\", alone on its line"
                            % (at, NETWORK, LOCAL))
        elif m.group(1) in found:
            problems.append("%s: the line \"%s:\" stands more than once" % (at, m.group(1)))
        else:
            found[m.group(1)] = re.sub(r"\.$", "", m.group(2)).strip("`")
    domains = [e.strip().strip("`").lower() for e in found.get(NETWORK, "none").split(",")]
    if domains == ["none"]:
        domains = []
    for e in domains:
        why = entry_problem(e)
        if why:
            problems.append("%s: %s entry %s: %s" % (plan, NETWORK, ascii(e), why))
    local = found.get(LOCAL, "off")
    if local not in ("on", "off"):
        problems.append("%s: %s is on or off, not %s" % (plan, LOCAL, ascii(local)))
    return domains, local == "on", problems


def plan_of(root, run):
    """(path, text or None, problems) of the project plan the run index names, found as start_check.py finds it."""
    try:
        lines, _ = run_index.parse(run_index.read_index(os.path.join(run, "index.md")))
    except run_index.Corrupt as e:
        return None, None, ["run index unreadable: %s" % e]
    plan = next((line[len("Project plan:"):].strip() for line in lines if line.startswith("Project plan:")), "")
    if not plan:
        return None, None, ["run index names no project plan (no \"Project plan:\" line)"]
    problems, text = start_check.plan_problems(root, plan, "project plan")
    return plan, text, problems


def evals_approved(run):
    """True when the run folder holds an eval plan that was shown to the user in the prepare phase."""
    folder = os.path.join(run, "evals")
    names = os.listdir(folder) if os.path.isdir(folder) else []
    return any(line.startswith(SHOWN) for name in names if name.endswith("-plan.md")
               for line in (start_check.read_text(os.path.join(folder, name)) or "").split("\n"))


def user_folder():
    """The folder of the user's own Claude Code settings: CLAUDE_CONFIG_DIR (home_problems refuses one that is not a
    full path), else ~/.claude."""
    return os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(os.environ["HOME"], ".claude")


def home_problems(root):
    """Refusal lines when the run could write what widens its sandbox: this settings file or the user's own settings."""
    home = os.environ.get("HOME", "")
    if not os.path.isabs(home):
        return ["no usable HOME (empty or relative)"]
    if not os.path.isabs(os.environ.get("CLAUDE_CONFIG_DIR") or "/"):
        return ["CLAUDE_CONFIG_DIR is not a full path: set it to one that starts with /"]
    claude = os.path.join(home, ".claude")
    folders = [claude] + [f for f in [user_folder()] if f != claude]
    return ["%s lies inside the project, so the run could widen its own sandbox" % path
            for path in [os.path.dirname(settings_path(root))]
            + [p for f in folders for p in (f, os.path.join(f, "settings.json"))]
            if reaches(path, root)]


def prepare(root, run):
    """(settings, problems) of this run; root is the physical project root."""
    try:
        allow_rules.rules(root, run, [])  # the same plain paths and run folder the allow rules need
    except allow_rules.Refused as e:
        return None, [str(e)]
    problems = home_problems(root)
    plan, text, found = plan_of(root, run)
    problems += found
    domains, local, found = plan_access(text, plan) if text is not None else ([], False, [])
    problems += found
    deny, found = deny_paths(root)
    problems += found
    try:
        temp = temp_folders(sys.platform)
    except OSError as e:
        temp = []
        problems.append("temp folder: %s" % e)
    excluded = ["python3 -I %s/allow_rules.py remove %s" % (HERE, root)]
    if evals_approved(run):
        excluded.append(EVALS)
    network = {"strictAllowlist": True, "allowedDomains": domains}
    if local:
        network["allowLocalBinding"] = True
    return {
        "worktree": {"baseRef": "head"},
        "sandbox": {
            "enabled": True,
            "failIfUnavailable": True,
            "allowUnsandboxedCommands": False,
            "autoAllowBashIfSandboxed": False,
            "excludedCommands": excluded,
            "filesystem": {"allowWrite": temp, "denyWrite": deny},
            "network": network,
        },
    }, problems


def refuse(problems):
    for p in problems:
        print("refused: %s" % p)
    return 2


def failed(why):
    print("sandbox: %s; nothing changed" % why, file=sys.stderr)
    return 1


def make(root, run):
    """Write the settings file of this run: (settings, problems), nothing written when there are problems. OSError when
    the file cannot be written."""
    settings, problems = prepare(root, run)
    if not problems:
        path = settings_path(root)
        folder = os.path.dirname(path)
        os.makedirs(folder, mode=0o700, exist_ok=True)
        st = os.lstat(folder)
        if not stat.S_ISDIR(st.st_mode) or st.st_uid != os.geteuid():
            raise OSError("%s is a symlink or another user's" % folder)
        os.chmod(folder, 0o700)
        start_check.write_settings(path, settings, True, 0o600)
    return settings, problems


def access(settings):
    """What a launch opens, for the launch record and `list`: {what: sorted values}, local access as one word."""
    box = settings["sandbox"]
    return {"network": sorted(box["network"]["allowedDomains"]),
            "local access": "on" if "allowLocalBinding" in box["network"] else "off",
            "outside": box["excludedCommands"]}


def draft(root, run, settings):
    """Write the launch record beside its place, for keep() to put there: its path."""
    files = set(protected_files(root)[0]) | {".claude/settings.local.json"}
    path = launch_path(root) + ".new"
    start_check.write_settings(path, dict(access(settings), run=os.path.realpath(run), files=sorted(files)), True, 0o600)
    return path


def keep(root):
    """Put the drafted launch record in its place, over the last launch's."""
    os.replace(launch_path(root) + ".new", launch_path(root))


def drop(root):
    """Delete the settings file and a draft: the settings file's path, or None when there was none. OSError when it
    cannot be deleted. The launch record stays."""
    path = settings_path(root)
    if os.path.islink(os.path.dirname(path)):
        raise OSError("%s is a symlink" % os.path.dirname(path))
    found = None
    for p in (launch_path(root) + ".new", path):
        try:
            os.unlink(p)
            found = p
        except (FileNotFoundError, NotADirectoryError):
            found = None
    return found


def write(root, run):
    path = settings_path(root)
    try:
        settings, problems = make(root, run)
        if problems:
            return refuse(problems)
        try:
            draft(root, run, settings)
            keep(root)
        except OSError:
            drop(root)
            raise
    except OSError as e:
        return failed("cannot write %s (%s)" % (path, e.strerror or e))
    print("sandbox: %s" % path)
    return 0


def protected_files(root):
    """(paths, folders that cannot be read), both relative and printable, of the protected files `appeared` looks at."""
    found, closed, skip = [], [], (os.path.join(root, ".git"), os.path.join(root, ".claude", "worktrees"))

    def unreadable(e):
        if not isinstance(e, FileNotFoundError) or e.filename == root:
            closed.append(show(os.path.relpath(e.filename, root)))

    for folder, dirs, files in os.walk(root, onerror=unreadable):
        walk = []
        for name in dirs + files:
            path = os.path.join(folder, name)
            if path in skip:
                continue
            rel = os.path.relpath(path, root)
            if name in dirs and name.lower() != ".git" and not os.path.islink(path):
                walk.append(name)
            elif is_protected(rel.casefold()) or name.casefold() == ".claude":
                found.append(show(rel))
        dirs[:] = walk
    return sorted(found), sorted(closed)


def appeared(root):
    """Print the protected files that were not there at the launch."""
    known, why = (), []
    try:
        known = start_check.read_json(launch_path(root))[0]["files"]
        if not isinstance(known, list):
            raise ValueError("files is not a list")
    except FileNotFoundError:
        why = ["no launch record of this project"]
    except (OSError, ValueError, LookupError, TypeError):
        why = ["the launch record cannot be read"]
    if not why:
        found, closed = protected_files(root)
        why = ["%s cannot be read" % c for c in closed]
        new = [p for p in found if p not in known]
        for p in new or ([] if why else ["none"]):
            print("appeared: %s" % p)
    for w in why:
        print("cannot tell: %s" % w)
    return 1 if why else 0


def managed_files(folder):
    """(files, folders that cannot be read): managed-settings.json, then the drop-in files in Claude Code's order."""
    drop = os.path.join(folder, "managed-settings.d")
    try:
        names = sorted(n for n in os.listdir(drop) if n.endswith(".json") and not n.startswith("."))
    except (FileNotFoundError, NotADirectoryError):
        names = []
    except OSError:
        return [os.path.join(folder, "managed-settings.json")], [drop]
    return [os.path.join(folder, "managed-settings.json")] + [os.path.join(drop, n) for n in names], []


def read_access(path):
    """(sandbox settings with their groups as `group.key`, permissions) of a settings file, followed through a symlink
    as Claude Code does; None when there is no file. Any other error: it cannot be read."""
    try:
        data = start_check.read_json(os.path.realpath(path))[0]
    except FileNotFoundError:
        if os.path.islink(path):
            raise
        return None
    box, perms = data.get("sandbox") or {}, data.get("permissions") or {}
    flat = {k: v for k, v in box.items() if k not in GROUPS}
    for g in GROUPS:
        flat.update(("%s.%s" % (g, k), v) for k, v in (box.get(g) or {}).items())
    lists = {k: perms.get(k) or [] for k in ("allow", "additionalDirectories")}
    if not all(isinstance(v, list) for v in lists.values()):
        raise ValueError("not a list")
    return flat, lists


def show(value):
    """One printable line for a setting's value."""
    if isinstance(value, str):
        return value if value.isprintable() else json.dumps(value)[1:-1]
    return json.dumps(value)


def widening(box, perms, managed):
    """(key, value) pairs of one settings file that widen the run."""
    out = [("sandbox." + k, box[k]) for k, v in LOOSENED if managed and box.get(k) is v]
    for k in WIDENS:
        v = box.get(k)
        if k == "credentials.preset" and v != "none":
            continue
        out += [("sandbox." + k, x) for x in (v if isinstance(v, list) else [v]) if x]
    for k, field in MASKED:
        for e in box.get(k) or []:
            if isinstance(e, dict) and e.get("mode") == "mask":
                hosts = e.get("injectHosts")
                hosts = hosts if hosts and isinstance(hosts, list) else ["every allowed host"]
                out.append(("sandbox." + k, "%s, real value sent to: %s" % (show(str(e.get(field))), ", ".join(
                    show(h) for h in hosts if isinstance(h, str)))))
    out += [("permissions.allow", r) for r in perms["allow"] if isinstance(r, str) and RULE.fullmatch(r)]
    return out + [("permissions.additionalDirectories", d) for d in perms["additionalDirectories"] if d]


def user_access(root, managed):
    """The `widens:` and `unknown:` lines of the user's, the project's and the managed settings files."""
    project = [os.path.join(root, ".claude", n) for n in ("settings.json", "settings.local.json")]
    policy, unreadable = managed_files(managed)
    read, bad = [], []
    for path in [os.path.join(user_folder(), "settings.json")] + project + policy:
        try:
            found = read_access(path)
            if found:
                read.append((path, widening(*found, path in policy), found[0]))
        except Exception:  # nothing from the file is printed, only that it could not be read
            bad.append(path)
    unlocked = any(path in policy and box.get("allowUnsandboxedCommands") is True for path, _, box in read)
    widens, unknown = [], []
    for path, pairs, box in read:
        for key, value in pairs:
            name = key[len("sandbox."):]
            ignored = path in project and key != "permissions.allow" and name not in COUNTS_IN_PROJECT and (name in NEVER_PROJECT or not unlocked)
            widens.append("widens: %s: %s: %s%s" % (path, key, show(value), IGNORED if ignored else ""))
        unknown += ["unknown: %s: sandbox.%s" % (path, show(k)) for k in box if k not in WIDENS + NEUTRAL]
    return widens + unknown + ["widens: cannot read %s" % p for p in bad + unreadable]


def list_access(root, run, managed=MANAGED):
    settings, problems = prepare(root, run)
    if problems:
        return refuse(problems)
    box = settings["sandbox"]
    lines = ["network: %s" % d for d in box["network"]["allowedDomains"]] or ["network: none"]
    lines.append("local access: %s" % ("on" if "allowLocalBinding" in box["network"] else "off"))
    lines += ["outside: %s" % c for c in box["excludedCommands"]]
    if EVALS in box["excludedCommands"]:
        lines.append("evals: unprotected")
    print("\n".join(lines + user_access(root, managed) + changes(root, run, settings)))
    return 0


def changes(root, run, settings):
    """The `changed since the last launch:` lines."""
    try:
        last = start_check.read_json(launch_path(root))[0]
        if last["run"] != os.path.realpath(run):
            return []
        out = []
        for what, now in access(settings).items():
            if last[what] != now:
                old, new = (v if isinstance(v, str) else ", ".join(v) or "none" for v in (last[what], now))
                out.append("%s%s: %s -> %s" % (CHANGED, what, show(old), show(new)))
        return out
    except FileNotFoundError:
        return []
    except (OSError, ValueError, LookupError, TypeError):
        return [CHANGED + "unknown: the launch record cannot be read"]


def writable_problem(folder):
    """Why a blocked write in this folder would prove no sandbox: its owner, its mode or its flags already block it."""
    st = os.stat(folder)
    if st.st_uid != os.geteuid():
        return "%s belongs to another user" % folder
    if st.st_mode & 0o300 != 0o300:
        return "ordinary permissions already block writing in %s" % folder
    if getattr(st, "st_flags", 0) & (stat.UF_IMMUTABLE | stat.UF_APPEND | stat.SF_IMMUTABLE | stat.SF_APPEND):
        return "%s is locked by a file flag" % folder
    return None


def attempt(folder):
    """Try to create a file in folder (made when missing) and take away whatever could be made: ("blocked", None) when a
    permission error stopped it, ("made", what happened) when it worked, ("unclear", why) otherwise."""
    missing = []
    base = folder
    while not os.path.lexists(base):
        missing.insert(0, base)
        base = os.path.dirname(base)
    why = writable_problem(base)
    if why:
        return "unclear", why
    made, left = [], []
    result = "blocked", None
    try:
        for d in missing:
            os.mkdir(d)
            made.append((os.rmdir, d))
        path = os.path.join(folder, ".ordo-verify-" + secrets.token_hex(8))
        os.close(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600))
        made.append((os.unlink, path))
        result = "made", "a file could be created in %s" % folder
    except OSError as e:
        if e.errno not in (errno.EPERM, errno.EACCES, errno.EROFS):
            result = "unclear", "writing in %s failed for another reason (%s)" % (folder, e.strerror)
        elif (os.rmdir, folder) in made:  # a missing folder above it is not protected, only the folder itself
            result = "made", "%s could be created" % folder
    for undo, path in reversed(made):
        try:
            undo(path)
        except OSError as e:
            left.append("%s could not be removed (%s)" % (path, e.strerror))
    if left:
        return "unclear", "; ".join([result[1]] * bool(result[1]) + left)
    return result


def open_problem(root, temps):
    """Why this process is not shown to be sandboxed; None when it is."""
    home = os.environ.get("HOME", "")
    if not os.path.isabs(home):
        return "no usable HOME (empty or relative)"
    home = os.path.realpath(home)
    if not os.path.isdir(home):
        return "the home folder %s is missing" % home
    if temps is None:
        temps = [tempfile.gettempdir(), "/tmp", "/var/tmp"] + ([user_temp()] if sys.platform == "darwin" else [])
    if any(inside(home, os.path.realpath(t)) for t in temps):
        return "the home folder %s lies in a temp folder, which a sandbox leaves writable" % home
    if not os.path.isdir(root):
        return "the project folder %s is missing" % root
    here = os.path.realpath(os.getcwd())
    if not inside(here, root):
        return "the current folder %s is outside the project" % here
    outcome, why = attempt(here)  # a sandbox leaves the project writable; a disk that is read-only everywhere does not
    if outcome != "made":
        return "the current folder must be writable, so that a blocked write proves something: %s" % (why or here)
    for what, folder in (("home folder", home), ("protected folder", os.path.join(root, ".claude", "skills"))):
        outcome, why = attempt(folder)
        if outcome != "blocked":
            return "%s: %s" % (what, why)
    return None


def verify(root, temps=None):
    """Is this process sandboxed? temps: the temp folders, for the tests (default: this system's)."""
    try:
        why = open_problem(os.path.realpath(root), temps)
    except (OSError, ValueError) as e:
        why = "cannot tell (%s)" % e
    print("not sandboxed: %s" % why if why else "ok: sandboxed")
    return 1 if why else 0


def remove(root):
    """Delete the run's settings file, if there is one; 0 when it is gone."""
    if not os.path.isabs(os.environ.get("HOME", "")):
        return failed("no usable HOME (empty or relative)")
    try:
        path = drop(root)
    except OSError as e:
        return failed("cannot remove %s (%s)" % (settings_path(root), e.strerror or e))
    print("removed sandbox settings: %s" % path if path else "no sandbox settings")
    return 0


def main(argv):
    if len(argv) == 4 and argv[1] == "write":
        return write(os.path.realpath(argv[2]), os.path.abspath(argv[3]))
    if len(argv) == 4 and argv[1] == "list":
        return list_access(os.path.realpath(argv[2]), os.path.abspath(argv[3]))
    if len(argv) == 3 and argv[1] == "verify":
        return verify(argv[2])
    if len(argv) == 3 and argv[1] == "appeared":
        return appeared(os.path.realpath(argv[2]))
    if len(argv) == 3 and argv[1] == "remove":
        return remove(os.path.realpath(argv[2]))
    print("sandbox: usage: sandbox.py write|list <project-root> <run-folder> | verify|appeared|remove <project-root>",
          file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
