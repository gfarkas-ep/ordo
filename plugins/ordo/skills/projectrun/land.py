#!/usr/bin/env python3
"""Land (ordo plugin, /ordo:projectrun): merge a run's branches without a checkout, or refuse and move nothing.

    python3 -I land.py task <run-folder> <item> <task>
    python3 -I land.py prepare <run-folder> <item> --target <branch>
    python3 -I land.py finish <run-folder> <item> <item hash> <target hash> --target <branch>
    python3 -I land.py run <run-folder> --target <branch>

<run-folder> is the run folder's absolute path, <root>/docs/projectruns/<name>; <root> is the top folder of the
project's git repository. The run branch is projectrun/<name>, an item's branch projectrun/<name>-<item>, a task's
projectrun/<name>-<item>-<task>; <item> is one of the run index's items. --target is the target branch
fixed at the launch, as the run prompt names it; the `Target branch:` line of the project plan the run index names (read
as start_check.py reads it) must still say the same, since a script in the run can edit that file.

task     merges the task branch into the item branch. Prints `merged: <item branch> <hash>`.
prepare  merges the target into the item branch (already contained: nothing to merge). Prints `prepared: <item branch>
         <hash> target <hash>`; the full suite then runs on that item hash.
finish   merges the item branch into the target, only while both branches still stand at the two hashes prepare
         printed and the item contains the target. Prints `landed: <target> <merge hash>`.
run      merges the run branch into the target. Prints `landed: <target> <merge hash>`.
When the branch to merge is already contained, task, finish and run move nothing, print `up to date: <receiving
branch> <hash>` and exit 0.

In the sandbox of a run every checkout of another branch fails, so nothing is checked out here: the merge is built with
`git merge-tree --write-tree`, `git commit-tree` and `git update-ref <ref> <new> <old>` (git 2.38 or later). No index,
working tree or worktree changes. A merge commit always has two parents, the receiving branch first, also where a
fast-forward is possible, and the message git itself would write. It is signed when the project's git config signs
commits (commit.gpgsign).

Checks, all of them before a branch moves. The first that fails gives the one line on stdout:
  target changed: the plan names <x>, the run was launched for <y>      prepare, finish and run; <x> is `none` when the
                                        plan cannot be read or has no target line
  checked out: <branch> in <folder>     the receiving branch (finish: the item branch too) is checked out in a worktree;
                                        an unlocked worktree entry whose folder is gone does not count
  moved: <branch> is at <hash>, not at <hash>       finish: not the given hash; any command: it moved during the merge
  not prepared: <item branch> does not contain <target>                 finish
  conflict: <path>, ...
  protected: <path>, ...                finish and run: against the target's tree, the merge adds, changes, renames or
                                        deletes a protected file (protected.py; names also compared in full case
                                        folding, as macOS does), or puts a file, symlink or submodule in place of a
                                        `.claude` folder. Also `<path> (<link> links to it)`: the changed path is where
                                        a protected path that is a symlink leads, on the target or in the result, or a
                                        link on the way there
  not scanned: <path> (a submodule)     an added or changed submodule: its content is not in this repository, so
                                        neither secrets nor protected files in it can be seen
  secret: <path>:<line> <class>, ...    secret_scan.py finds a secret in a file the merge adds or changes in the
                                        receiving branch, read from the merge's tree; the matched text is never printed.
                                        Run records are refused too (run.md, End of the run)
Links are followed inside the tree only, never on disk, with names compared as macOS compares them. Not seen: a changed
link that is not on the way from a protected path (`docs` linked to another folder that has a CLAUDE.md of its own).

No program of the git config runs, apart from the one that signs: no hook (commit hooks included), fsmonitor, pager,
diff program, textconv or filter. A file that both sides changed and that has a merge driver is a conflict, for a
helper to merge in its own worktree. Replacement objects (git replace) and the caller's GIT_* variables other than
identity and config file places are ignored, and missing objects of a partial clone are not fetched.

Exit codes: 0 done; 1 refused by a check, nothing moved; 2 usage, a bad name, a missing branch, git too old, a git
error or any crash (one `land: ...` line on stderr), nothing moved. Merge objects built before a refusal stay unused in
the repository until git's own clean-up.

Standard library plus protected.py, run_index.py, secret_scan.py and start_check.py (same folder); spawns only `git`
(each call at most TIMEOUT seconds); no network.
"""
import collections
import os
import re
import subprocess
import sys
import unicodedata

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import run_index  # noqa: E402
import secret_scan  # noqa: E402
import start_check  # noqa: E402
from protected import is_protected  # noqa: E402

SYMLINK, SUBMODULE = "120000", "160000"  # modes of a tree's entries
MAX_LINKS = 40  # links followed one after the other before it counts as a loop, as the system does
TIMEOUT = 60  # seconds, for each git call
HASH = re.compile(r"[0-9a-f]{40}|[0-9a-f]{64}", re.ASCII)
WORDS = {"task": 5, "prepare": 6, "finish": 8, "run": 5}  # how many words each command line has, land.py included
KEEP_ENV = re.compile(r"GIT_(?:(?:AUTHOR|COMMITTER)_(?:NAME|EMAIL|DATE)|CONFIG_(?:GLOBAL|SYSTEM|NOSYSTEM))")


class Refused(Exception):
    """A check says no: exit 1, the reason on stdout."""


class Failure(Exception):
    """The merge cannot be judged or made: exit 2, the reason on stderr."""


def show(text):
    """The text on one line: every character that is not printable written as an escape."""
    return "".join(c if c.isprintable() else c.encode("unicode_escape").decode("ascii") for c in text)


class Repo:
    def __init__(self, root):
        self.root = root
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_") or KEEP_ENV.fullmatch(k)}
        self.env.update(GIT_NO_REPLACE_OBJECTS="1", GIT_NO_LAZY_FETCH="1", GIT_TERMINAL_PROMPT="0")
        version = re.match(r"git version (\d+)\.(\d+)", self.line("version"))
        if not version or (int(version.group(1)), int(version.group(2))) < (2, 38):
            raise Failure("needs git 2.38 or later")
        self.silence()
        top = self.line("rev-parse", "--show-toplevel")
        if os.path.realpath(top) != os.path.realpath(root):
            raise Failure("%s is not the top folder of a git repository" % show(root))

    def silence(self):
        """Switch off every program the git config names (header), through config entries in the environment, which win
        over every config file."""
        off = {"core.hooksPath": os.devnull, "core.fsmonitor": "false", "core.pager": "cat", "merge.renormalize": "false"}
        keys = self.git("config", "-z", "--name-only", "--get-regexp", r"^(merge\..*\.driver|hook\..*\.command)$",
                        codes=(0, 1))[1].decode("utf-8", "surrogateescape")
        for key in filter(None, keys.split("\0")):
            if key.startswith("merge."):
                off[key] = "exit 1"  # git's sign for a conflict
            else:
                off[key[:-len("command")] + "enabled"] = "false"
        self.env["GIT_CONFIG_COUNT"] = str(len(off))
        for i, (key, value) in enumerate(off.items()):
            self.env["GIT_CONFIG_KEY_%d" % i], self.env["GIT_CONFIG_VALUE_%d" % i] = key, value

    def git(self, *args, data=None, codes=(0,)):
        """(exit code, stdout bytes) of one git call; any exit code not in codes is a Failure."""
        given = {"stdin": subprocess.DEVNULL} if data is None else {"input": data}
        try:
            r = subprocess.run(["git", *args], cwd=self.root, env=self.env, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, timeout=TIMEOUT, **given)
        except subprocess.TimeoutExpired:
            raise Failure("git %s took longer than %d s" % (args[0], TIMEOUT))
        except OSError as e:
            raise Failure("cannot run git (%s)" % (e.strerror or type(e).__name__))
        if r.returncode not in codes:
            said = r.stderr.decode("utf-8", "replace").strip().split("\n")[0]
            raise Failure("git %s failed (exit %d): %s" % (args[0], r.returncode, show(said)))
        return r.returncode, r.stdout

    def line(self, *args, **kw):
        return self.git(*args, **kw)[1].decode("utf-8", "surrogateescape").rstrip("\n")

    def branch(self, name):
        """The commit hash of a local branch."""
        ref = "refs/heads/" + name
        shown = self.line("for-each-ref", "--format=%(refname)%00%(objectname)%00%(symref)", ref)
        found, commit, symref = (shown.split("\0") + [""] * 2)[:3]
        if found != ref:
            raise Failure("no branch %s" % show(name))
        if symref:
            raise Failure("%s is a symbolic ref to %s, not a branch of its own" % (show(name), show(symref)))
        return commit

    def holder(self, name):
        """The folder of a worktree that has the branch checked out, or None. An entry whose folder is gone does not
        count, unless it is locked (git's way to keep a worktree on a disk that is not always there)."""
        for entry in self.line("worktree", "list", "--porcelain", "-z").split("\0\0"):
            words = [x.partition(" ")[::2] for x in entry.split("\0")]
            folder = words[0][1]
            if ("branch", "refs/heads/" + name) in words:
                if any(key == "locked" for key, _ in words):
                    return folder
                try:
                    os.lstat(folder)
                    return folder
                except (FileNotFoundError, NotADirectoryError):
                    pass
        return None

    def blobs(self, ids):
        """The bytes of each blob, in order."""
        data = self.git("cat-file", "--batch", data="".join(i + "\n" for i in ids).encode("ascii"))[1] if ids else b""
        out, pos = [], 0
        for i in ids:
            end = data.index(b"\n", pos)
            head = data[pos:end].decode("ascii", "replace").split(" ")
            if head[:2] != [i, "blob"]:
                raise Failure("cannot read the object %s" % i)
            out.append(data[end + 1:end + 1 + int(head[2])])
            pos = end + 2 + len(out[-1])
        return out

    def contains(self, commit, other):
        return self.git("merge-base", "--is-ancestor", other, commit, codes=(0, 1))[0] == 0


def read_run(root, folder):
    """(the run's items, the target branch the plan names or None): the run index, and the `Target branch:` line of the
    project plan the index names, as start_check.py reads both."""
    try:
        lines, rows = run_index.parse(run_index.read_index(os.path.join(folder, "index.md")))
    except run_index.Corrupt as e:
        raise Failure("run index unreadable: %s" % show(str(e)))
    plan = next((x[len("Project plan:"):].strip() for x in lines if x.startswith("Project plan:")), "")
    text = start_check.read_text(os.path.join(root, plan)) if start_check.under(plan, "docs/plans") else None
    target = next((m.group(1) for x in (text or "").split("\n") for m in [start_check.TARGET.fullmatch(x)] if m), None)
    return [item for _, item, _ in rows], target


def merged_tree(repo, old, new):
    """The tree of the merge of commit new into commit old; Refused on a conflict."""
    code, out = repo.git("merge-tree", "--write-tree", "-z", "--name-only", old, new, codes=(0, 1))
    tree, *fields = out.decode("utf-8", "surrogateescape").split("\0")
    if code == 0:
        return tree
    paths = fields[:fields.index("")]
    i = len(paths) + 1
    while not paths and i < len(fields) and fields[i].isdigit():  # a conflict git ties to no file: its message's paths
        n = int(fields[i])
        if fields[i + n + 1].startswith("CONFLICT"):
            paths = fields[i + 1:i + n + 1]
        i += n + 3
    raise Refused("conflict: %s" % ", ".join(show(p) for p in paths))


def changes(repo, old, tree):
    """[(path, new mode, new object, status letter)] of what the tree changes against commit old, renames off.
    Submodules always count: a .gitmodules in the working copy could say `ignore = all`."""
    out = repo.git("diff-tree", "-r", "-z", "--raw", "--no-abbrev", "--no-renames", "--no-ext-diff", "--no-textconv",
                   "--ignore-submodules=none", old, tree)[1].decode("utf-8", "surrogateescape").split("\0")
    rows = []
    for meta, path in zip(out[0::2], out[1::2]):
        _, mode, _, blob, status = meta.split(" ")
        rows.append((path, mode, blob, status))
    return rows


def key(name):
    """A name as macOS compares it: any letter case, any Unicode form."""
    return unicodedata.normalize("NFC", name.casefold())


class Node:
    """A name in a tree: what is under it, and the files and links that have it (several when only case differs)."""

    def __init__(self, at):
        self.at, self.kids, self.files, self.links = at, {}, [], []  # at: the names (keys) from the root to here


def read_tree(repo, tree):
    """The top Node of a commit's or tree's files, with the text of each link."""
    out = repo.git("ls-tree", "-r", "-z", "--full-tree", tree)[1].decode("utf-8", "surrogateescape").split("\0")
    top, links = Node(()), []
    for meta, _, path in (x.partition("\t") for x in out if x):
        mode, _, blob = meta.split(" ")
        node = top
        for name in map(key, path.split("/")):
            node = node.kids.setdefault(name, Node(node.at + (name,)))
        if mode == SYMLINK:
            links.append((node, path, blob))
        else:
            node.files.append(path)
    for (node, path, _), text in zip(links, repo.blobs([blob for *_, blob in links])):
        node.links.append((path, text.decode("utf-8", "surrogateescape")))
    return top


def follow(top, root, folder, text):
    """(the links passed on the way, the Node reached or None) for a link with this text in the folder (keys from the
    root). None: outside the repository, a loop, or nothing there."""
    base = tuple(map(key, root.strip("/").split("/")))  # places are full paths, so a link may leave and come back
    place, todo, passed = base + folder, [], []
    while text is not None or todo:
        if text is not None:  # a link's text: its names come before what is left of the path it stood in
            place = () if text.startswith("/") else place
            todo += reversed(text.split("/"))
            text = None
        name = todo.pop()
        if name == "..":
            place = place[:-1]
        elif name not in ("", "."):
            node = find(top, base, place + (key(name),))
            if node and node.links:
                path, text = node.links[0]
                passed.append(path)
                if len(passed) > MAX_LINKS:
                    return passed, None
            else:
                place += (key(name),)
    return passed, find(top, base, place)


def find(top, base, place):
    """The Node at a full path (keys), or None."""
    node = top if place[:len(base)] == base else None
    for name in place[len(base):]:
        node = node and node.kids.get(name)
    return node


def linked(repo, tree):
    """{path: link} of every file and link in the tree that a protected path leads to through symlinks; link is the one
    it starts from. The walk goes down the tree and through each link with the only part of the path walked that
    is_protected still needs: ".git" once everything below is protected, ".claude" right under one, else "". Each place
    is walked once for each of these, so links in a circle end."""
    top, root = read_tree(repo, tree), os.path.realpath(repo.root)
    found, seen, todo = {}, set(), collections.deque([(top, "", None)])  # links go to the end: real places come first
    while todo:
        node, above, start = todo.popleft()
        if (node.at, above) in seen:
            continue
        seen.add((node.at, above))
        for name, kid in node.kids.items():
            path = "%s/%s" % (above, name) if above else name
            below = ".git" if is_protected(path + "/x/y") else ".claude" if name == ".claude" else ""
            if start and is_protected(path):
                found.update((f, start) for f in kid.files if f not in found)
            for link, text in kid.links:
                first = start if above and start else link
                passed, end = follow(top, root, node.at, text)
                reached = passed if below or is_protected(path) else []
                if end:
                    reached = reached + (end.files if is_protected(path) else [])
                    todo.append((end, below, first))
                found.update((f, first) for f in reached if f not in found)
            if kid.kids:
                todo.appendleft((kid, below, start))
    return found


def protected_check(repo, old, tree, rows):
    """Refused when a changed path is protected, or is where a protected path that is a link leads, on the target (old)
    or in the result (tree). Compared in full case folding too, as macOS does (a long s is an s there). The rows hold
    no folders, so one named .claude is a file, symlink or submodule in its place."""
    links = dict(linked(repo, tree), **linked(repo, old)) if rows else {}
    found = []
    for path, *_ in rows:
        if is_protected(path.casefold()) or path.casefold().split("/")[-1] == ".claude":
            found.append(show(path))
        elif path in links:
            found.append("%s (%s links to it)" % (show(path), show(links[path])))
    if found:
        raise Refused("protected: %s" % ", ".join(found))


def secret_check(repo, rows):
    """Refused when an added or changed file holds a secret, read from the tree (a symlink: its target's text)."""
    rows = [r for r in rows if r[3] != "D"]
    links = [path for path, mode, *_ in rows if mode == SUBMODULE]
    if links:
        raise Refused("not scanned: %s" % ", ".join("%s (a submodule)" % show(p) for p in links))
    found = []
    for (path, *_), text in zip(rows, repo.blobs([r[2] for r in rows])):
        for line in secret_scan.report("", text, secret_scan.find(text)):  # ":<line>: <class>"
            _, number, name = line.split(":")
            found.append("%s:%s%s" % (show(path), number, name))
    if found:
        raise Refused("secret: %s" % ", ".join(found))


def merge(repo, into, source, free, expect=None, protect=False):
    """Merge branch source into branch into, after every check: no branch in free is checked out, each branch in
    expect stands at the hash given there, and the source then contains the receiving branch. (moved, the hash branch
    into then has, the source's hash)."""
    at = {}
    for name in (into, source):
        at[name] = repo.branch(name)
        folder = repo.holder(name) if name in free else None
        if folder:
            raise Refused("checked out: %s in %s" % (name, show(folder)))
    old, new = at[into], at[source]
    for name, given in (expect or {}).items():
        if at[name] != given:
            raise Refused("moved: %s is at %s, not at %s" % (name, at[name], given))
    if expect and not repo.contains(new, old):
        raise Refused("not prepared: %s does not contain %s" % (source, into))
    if repo.contains(old, new):
        return False, old, new
    tree = merged_tree(repo, old, new)
    rows = changes(repo, old, tree)
    if protect:
        protected_check(repo, old, tree, rows)
    secret_check(repo, rows)
    message = repo.git("fmt-merge-msg", "--into-name", into,
                       data=("%s\t\tbranch '%s' of .\n" % (new, source)).encode("utf-8"))[1]
    sign = repo.line("config", "--type=bool", "--get", "commit.gpgsign", codes=(0, 1)) == "true"
    commit = repo.line("commit-tree", *(["-S"] if sign else []), "-p", old, "-p", new, "-F", "-", tree, data=message)
    try:
        repo.git("update-ref", "-m", "land.py: merge %s" % source, "refs/heads/" + into, commit, old)
    except Failure:
        now = repo.branch(into)
        if now == old:
            raise
        if now != commit:  # equal: the ref did move before the call failed (a timeout)
            raise Refused("moved: %s is at %s, not at %s" % (into, now, old))
    return True, commit, new


def run(argv):
    command = argv[1] if len(argv) > 1 else None
    if len(argv) != WORDS.get(command) or (command != "task" and argv[-2] != "--target"):
        raise Failure("usage: land.py task <run-folder> <item> <task> | prepare <run-folder> <item> --target <branch> | "
                      "finish <run-folder> <item> <item hash> <target hash> --target <branch> | run <run-folder> "
                      "--target <branch>")
    folder, rest = os.path.normpath(argv[2]), argv[3:] if command == "task" else argv[3:-2]
    runs, name = os.path.split(folder)
    root = os.path.dirname(os.path.dirname(runs))
    if not (os.path.isabs(folder) and run_index.FOLDER.fullmatch(name)
            and runs == os.path.join(root, "docs", "projectruns")):
        raise Failure("bad run folder (the absolute path <root>/docs/projectruns/<YYYY-MM-DD>-<slug>)")
    for what, word in zip(("item", "task"), rest[:2 if command == "task" else 1]):
        if not run_index.ITEM.fullmatch(word):
            raise Failure("bad %s name (lower case, digits, hyphens, at most 64)" % what)
    if command == "finish" and not all(HASH.fullmatch(h) for h in rest[1:]):
        raise Failure("bad commit hash (the full lower-case hash, 40 or 64 hex characters)")
    items, planned = read_run(root, folder)
    if rest and rest[0] not in items:
        raise Failure("no item %s in the run index" % rest[0])
    repo = Repo(root)
    branch = "projectrun/" + name
    item = "%s-%s" % (branch, rest[0]) if rest else None
    if command == "task":
        moved, commit, _ = merge(repo, item, "%s-%s" % (item, rest[1]), free=(item,))
        return "%s: %s %s" % ("merged" if moved else "up to date", item, commit)
    target = argv[-1]
    if planned != target:
        raise Refused("target changed: the plan names %s, the run was launched for %s"
                      % (show(planned or "none"), show(target)))
    if command == "prepare":
        _, commit, contained = merge(repo, item, target, free=(item,))
        return "prepared: %s %s target %s" % (item, commit, contained)
    if command == "finish":
        moved, commit, _ = merge(repo, target, item, free=(target, item), expect={item: rest[1], target: rest[2]},
                                 protect=True)
    else:
        moved, commit, _ = merge(repo, target, branch, free=(target,), protect=True)
    return "%s: %s %s" % ("landed" if moved else "up to date", target, commit)


def main(argv):
    sys.stdout.reconfigure(encoding="utf-8")  # a path is printed as it is, whatever the locale
    sys.stderr.reconfigure(encoding="utf-8")
    try:
        print(run(argv))
        return 0
    except Refused as e:
        print(e)
        return 1
    except Failure as e:
        print("land: %s" % e, file=sys.stderr)
        return 2
    except Exception as e:  # fail closed: a crash is never a landing
        print("land: failed (%s)" % type(e).__name__, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
