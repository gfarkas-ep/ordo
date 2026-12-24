"""Run mode of the ordo Bash guard (ordo:projectrun): imported by guard_bash.py only when ORDO_PROJECTRUN is set.

guard_bash.py main() denies the four families first (check), then asks run_check() here; any error, an import
of this file that fails included, denies the command as run-error.

Run mode (ordo:projectrun): when ORDO_PROJECTRUN is set and not empty (the launch sets it to the run folder,
<root>/docs/projectruns/<YYYY-MM-DD>-<slug>, for the run session and its helpers), the four families are denied
whatever the switch says, and so are, by argv as in guard_bash.py (sudo, env, `git -C` and shell heredocs looked through):
  run-push        any `git push`
  run-tag         any `git tag`
  run-amend       `git commit --amend`, or any prefix of it from `--am` (git takes unique prefixes), before `--`
  run-target      what would put the target branch on a checkout or move it by a typed command (land.py alone lands, item
                  38): `git switch` or `checkout` to it, or making it; `git merge` or `git commit` while it is the current
                  branch (with no known target: a commit on any branch but the run's). Named in any letter case
  run-merge       `git merge` while the current branch is not a run branch; `git merge --abort` passes anywhere
  run-branch      `git switch` and `checkout` unless every option is on a short allowlist and each branch is one the run
                  may use: -q/--quiet, -m/--merge; a new branch only as the separate words `switch -c|--create <run
                  branch> [<base>]` or `checkout -b <run branch> [<base>]`; `switch --detach [<branch>]`; `switch
                  --ignore-other-worktrees <item or task branch>`. <base> and <branch> are the target or a run branch,
                  by its plain name; any other option (stuck, clustered, short or abbreviated forms such as -Cmain, -qB,
                  -d, --force-cr included) is refused. A path checkout (`<tree-ish> -- <path>...`) is not a switch;
                  `<x> --` with no path is.
  run-wrapped     a `git` word behind xargs or parallel, which take git's subcommand from stdin
  run-option      a command off the run's closed lists (the tables RUN_GIT, RUN_WORKTREE_LIST, RUN_EVAL, RUN_TEST below;
                  an option is matched as a whole word, so an abbreviated, stuck or clustered form is refused):
                  - git: a subcommand other than add, commit, merge, worktree list, switch, checkout,
                    status, diff, log, ls-files and the read-only branch, show, grep, rev-parse (spec AC49; so
                    config, stash, reset, an alias); an option of one of these that is
                    not listed (so --output, --ext-diff, --textconv, --no-index, commit -F/-t/-C/-e/-S, add -f/-p,
                    merge -s/-X/--ff-only, grep -O/-f, branch -D/-m or a name without --list, rev-parse --git-path,
                    ls-files --exclude-from/-X);
                    an option before the subcommand other than -C, --no-pager, -P, --no-optional-locks and, as the
                    two words `-c core.pager=cat` once, before status, diff, log, ls-files, branch, show, grep or
                    rev-parse only (so any other -c, --config-env, --exec-path, --git-dir, --work-tree); a NAME=value
                    word before git (GIT_DIR, GIT_CONFIG_*, EDITOR, HOME);
                  - a run helper (python3 -I <plugin>/skills/projectrun/<x>.py) in another form than decision_log.py
                    append|add-commit, run_index.py set|read, secret_scan.py scan|redact, transcript_archive.py
                    archive|verify, usage_capture.py read, sandbox.py verify|appeared <root>, land.py task <run
                    folder> <item> <task>|prepare <run folder> <item> --target <target>|finish <run folder> <item>
                    <item hash> <target hash> --target <target>|run <run folder> --target <target> (full hashes, the
                    target as the plan names it), start_check.py cleanup <root> and check <root> <run folder> (a session under a stale marker clears it), run_files.py park <run
                    folder> <item> D-<n>|write <run folder> report.md or evals/<item>-<k>.comparison.md|roadmap-final
                    <run folder>, audit.py verify|view|session <run folder>, copy <run folder> <item>, blocks <run folder> [--agent <id>=<item>]... [--limit <n>], or
                    behind other words, or fed a here-document whose delimiter is not quoted (<<'X', <<"X" or a backslash before X);
                  - another copy of land.py, sandbox.py or allow_rules.py, called with one of its subcommands;
                  - the two commands that run outside the sandbox, unless alone in their call: `python3 -I
                    <plugin>/skills/projectrun/allow_rules.py remove <root>` in exactly this text, and `claude plugin
                    eval ...` starting with these words (chained, piped, redirected, with a substitution, behind other
                    words or an environment prefix, or with a full path to the program: refused);
                  - `claude plugin eval` without --no-publish (it publishes its report to claude.ai by default) or
                    with an option that is not listed (so --mocks, --allow-real-servers, --keep-temp,
                    --publish-report, a `claude` option before `plugin`), or `eval init`;
                  - `python... -m pytest|unittest` with an option that is not listed (so pytest --basetemp,
                    --junitxml, -o, -c, -p, --rootdir).
  run-path        a path the run may not use:
                  - git anywhere but in the project's own repository (the cwd after `cd` and -C, physical path;
                    unknown counts as outside; so does a folder with a `.git` of its own, other than the root and
                    the run's worktrees, or one laid out as a repository); a revision or path word of git that starts with /
                    or ~ or holds a `..` part and leaves the project, or holds a `$`, a backtick or a brace expansion;
                  - `>|`, `>&file` and `>(command)` after any command; a redirection (`>`, `>>`, `2>`, `&>`, `<>`,
                    and `<`: a file read into the decision log) of any command, a file given to secret_scan.py or
                    to decision_log.py --excerpt, and eval's target, --eval-dir, --json, --output-dir and --report,
                    unless the physical path is under the project root and not under a `.git`, not `.claude/
                    settings.json`, `.claude/settings.local.json` or `.claude/ordo` at any depth, not a CLAUDE.md
                    (names in any case), or is under /tmp or $TMPDIR, or is /dev/null, stdin, stdout or stderr; a
                    path with a `$`, a backtick, a glob or a brace expansion, or after a `cd` to such a folder, to
                    `-` or a pushd, counts as unknown and is refused;
                  - a run folder given to a helper that is not the run's own; a file given to transcript_archive.py
                    archive other than the payload's transcript_path and the files under its <name>/subagents/.
  run-unparsed    a command, or a quoted string or substitution in one, that cannot be tokenised or is nested deeper
                  than 3 levels and holds `git`, `>`, `claude`, `python`, a backtick or `$(`; or a command that
                  the shell may read in another way than the guard (read_command below): a carriage return outside
                  quotes, a NUL, $'...', a comment, `case` or a quoted text of several words in a "$(...)";
                  and in several lines with a `<<`, a `<<X` in quotes or a comment that a later line X closes, a
                  here-document that no line closes, a bare delimiter over a body with a substitution. A quoted word
                  that no shell is given and that the guard cannot read is text unless it holds one of those words
  run-error       any error in the guard's checks (in a run the guard fails closed; outside a run it fails open)
  run-protected   an Edit, Write or NotebookEdit call (not a Bash command) whose path, as typed or resolved with
                  symlinks followed, is protected (spec AC48, protected() below): a `.claude/settings*.json`, anything
                  under `.claude/ordo`, `.claude/skills`, `.claude/agents`, `.claude/hooks` or a `.git`, a `.mcp.json`,
                  each at any depth, and every CLAUDE.md (names in any case); a call with no path or a relative one is
                  refused too. A settings deny rule would refuse these with no hook, so no audit line (probe
                  2026-12-20); the guard's denial is an audit `denied` outcome and a block.
The run branch is projectrun/<run folder name>; run branches are it and the item and task branches
projectrun/<run folder name>-<item>[-<task>] (lower case, digits, hyphens). The
target branch is the `Target branch:` line (start_check.py's form) of the plan the run index's `Project plan:` line
names, relative to the project root three folders above the run folder; unreadable: no target branch, so merges,
commits and switches are allowed on run branches only (a commit on a detached checkout too). The current branch is read from .git/HEAD (a worktree's `.git` file
followed) of the payload cwd, changed by each `cd <dir>` segment before the command and by `git -C`; unknown or
detached counts as no branch.
In a run every word of a command is read, not only the first. A word `git` (or `rm`) anywhere starts a command that
is checked for the families above, so `caffeinate git push` and `anyword --opt git push` are denied; a word that holds
whitespace (a quoted string) is checked as a command line of its own, so `su -c "git push"`, `env -S "git push"`,
`eval "..."` and `bash -c "..."` are denied too. This fails closed: `echo git push` and `grep "git push" notes.md` are
denied in a run. The words after git's own subcommand (a commit message) and the arguments of a run helper are text
and are read only where they hold `$(` or a backtick, which the shell runs inside double quotes.
The project root is the physical path three folders above the run folder; a marker that is no run folder leaves no
root, so every git command and every path is refused.
Threat model: the run mode catches typed mistakes; it is not a security boundary and does not stop a determined
agent. What a script may do is held by Claude Code's sandbox (skills/projectrun/sandbox.py); the run's audit log
(hooks/audit_hook.py: every tool call, hash-chained, outside the project) is the detection layer. Not inspected in a
run: scripts on disk, code an interpreter runs, shell variables and aliases (`g=git; $g push`, `export GIT_DIR=...` or
`builtin cd` in an earlier command), a command name built from an expansion (`${x:-}git`, `g${x}it`, `"$()"git`), a word
before git that changes its folder or environment (`env -C`, `sudo -D`), the git configuration and hooks already
there, other programs (`tee`, `cp`), and what a listed command's code does (a `--command` script, an eval's scaffold).
Outside a run (no marker) nothing here applies.

Standard library only; no file writes, no network, no subprocess. It resolves paths (symlinks included).
"""
import fnmatch
import os
import re
import stat
import unicodedata

from guard_bash import (ENV_ASSIGN, GIT_ARG_OPTS, HEREDOC, MAX_DEPTH, MAX_SWITCH_FILE, SEP, check, check_segment,
                        split_heredocs, strip_prefixes, tokenize)

RUN_FOLDER = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9][a-z0-9-]*", re.ASCII)
TARGET_LINE = re.compile(r"[-*]?\s*Target branch:\s*`?([^`\s]+?)`?\.?\s*")  # as skills/projectrun/start_check.py
RUN_HELPERS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "skills", "projectrun")
RUN_STUCK_OPT = re.compile(r"^-(?:-[\w-]+=|\w)")
RUN_STDIN_ARGS = {"xargs", "parallel"}  # they add words read from stdin to the command they run
RUN_SHELLS = ("bash", "sh", "zsh", "dash", "ksh")
RUN_RAW = re.compile(r"\bgit\b|>|\bclaude\b|python|`|\$\(")  # what an unparsed command must not hold in a run
REDIR, RIN = "\x00", "\x01"  # stand for an unquoted `>` and `<` in the words of a run command
RUN_REDIR = re.compile("([%s%s]+)" % (REDIR, RIN))
RUN_SHELLISH = re.compile(r"[$`*?\[]|\{[^}]*(?:,|\.\.)[^}]*\}")  # a path the shell changes: variable, glob, braces
RUN_GIT_GLOBAL = {"--no-pager", "-P", "--no-optional-locks"}  # and -C <dir inside the project>
RUN_PAGER = ["-c", "core.pager=cat"]  # the one `-c` the run may put before a read-only git subcommand (RUN_READ_ONLY)
RUN_READ_ONLY = {"status", "diff", "log", "ls-files", "branch", "show", "grep", "rev-parse"}
RUN_ITEM = re.compile(r"[a-z0-9][a-z0-9-]{0,63}", re.ASCII)  # an item name, as run_index.py takes it
RUN_NAMES = re.compile(r"[a-z0-9][a-z0-9-]*", re.ASCII)  # what follows the run branch: <item>[-<task>]
RUN_AGENT = re.compile(r"[A-Za-z0-9_-]{1,128}=[a-z0-9][a-z0-9-]{0,63}", re.ASCII)  # audit.py blocks --agent <id>=<item>
RUN_HASH = re.compile(r"[0-9a-f]{40}|[0-9a-f]{64}", re.ASCII)  # a full commit hash, as land.py takes it
# the helpers that move the target branch or the run's own limits, with their subcommands: no other copy of them runs
RUN_ONE_COPY = {"land.py": ("task", "prepare", "finish", "run"), "allow_rules.py": ("list", "add", "remove"),
                "sandbox.py": ("write", "list", "verify", "appeared", "remove")}


RUN_EDIT_TOOLS = {"Edit": "file_path", "Write": "file_path", "NotebookEdit": "notebook_path"}
RUN_CLAUDE_DIRS = ("ordo", "skills", "agents", "hooks")  # .claude/<these>/: add-ons, project skills, agents and hooks


def protected(path):
    """True when the path names a protected file (spec AC48), compared in lower case (the file system may ignore
    case): anything under a `.git` (or a worktree's `.git` file), a CLAUDE.md, a .mcp.json, a `.claude/settings*.json`
    or anything under `.claude/ordo|skills|agents|hooks`, each at any depth."""
    parts = path.lower().split(os.sep)
    return ".git" in parts or parts[-1] in ("claude.md", ".mcp.json") or any(
        a == ".claude" and (b in RUN_CLAUDE_DIRS or (k == len(parts) - 2 and fnmatch.fnmatchcase(b, "settings*.json")))
        for k, (a, b) in enumerate(zip(parts, parts[1:])))


def edit_check(tool, tool_input, cwd):
    """run-protected when an Edit, Write or NotebookEdit call's path is protected as typed or once resolved (symlinks
    followed), or cannot be known (no path, a relative path with no cwd); else None."""
    path = tool_input.get(RUN_EDIT_TOOLS[tool]) if isinstance(tool_input, dict) else None
    if not isinstance(path, str) or not path or not (os.path.isabs(path) or cwd):
        return "run-protected"
    path = os.path.join(cwd or "/", path)
    return "run-protected" if protected(os.path.normpath(path)) or protected(os.path.realpath(path)) else None


def opt_spec(flags, valued="", optval="", stuck=None):
    """A closed option list: flags take no value, valued take one (`--opt v` or `--opt=v`), optval only `--opt=v`
    or nothing, stuck is a pattern for forms such as -U5."""
    return set(flags.split()), set(valued.split()), set(optval.split()), re.compile(stuck) if stuck else None


# Run mode: every option a git subcommand may take. None of them writes a file outside the index and the work tree,
# reads one outside the project, runs a program or loads configuration (what is left out on purpose: the header).
RUN_DIFF = ("-p -u --patch -s --no-patch --stat --shortstat --numstat --summary --name-only --name-status "
            "--compact-summary --raw -z --no-color --check --full-index --binary -a --text -w -b --ignore-all-space "
            "--ignore-space-change --ignore-space-at-eol --ignore-blank-lines --ignore-cr-at-eol -R -M -C "
            "--find-renames --find-copies --no-renames --minimal --patience --histogram --no-ext-diff --no-textconv "
            "--exit-code --quiet -W --function-context --no-prefix --color --word-diff --abbrev ")
# valued: git itself takes the next word as the value (checked against git 2.56: -U, --unified, --min-parents and
# --max-parents do not, so they are here only in their stuck or `=` form)
RUN_DIFF_VALUED = "--diff-filter --diff-algorithm --inter-hunk-context -S -G "
RUN_DIFF_OPTVAL = "--stat --color --word-diff --abbrev --find-renames --find-copies --unified "
RUN_DIFF_STUCK = r"-U[0-9]+|-[MC][0-9]+%?|-[SG].+"
RUN_GIT = {
    "add": opt_spec("-A --all --no-all -u --update -v --verbose -n --dry-run -N --intent-to-add --ignore-errors "
                    "--ignore-missing --ignore-removal --no-ignore-removal --refresh --renormalize --sparse"),
    "commit": opt_spec("-a --all -q --quiet -v --verbose --allow-empty --allow-empty-message --no-verify -n --verify "
                       "-s --signoff --no-signoff --no-edit --no-gpg-sign --dry-run --short --porcelain --long "
                       "--status --no-status -o --only -i --include --branch -z",
                       "-m -am --message --trailer --cleanup"),
    "merge": opt_spec("--no-ff --abort --continue --no-edit --no-commit --commit -q --quiet -v --verbose --stat "
                      "--no-stat -n --log --no-log --no-verify --verify --signoff --no-signoff --no-gpg-sign "
                      "--no-squash --no-autostash --no-rerere-autoupdate --progress --no-progress", "-m", "--log"),
    "status": opt_spec("-s --short -b --branch --show-stash --long -v --verbose -z --ahead-behind --no-ahead-behind "
                       "--renames --no-renames --ignored --porcelain -u --untracked-files -sb",
                       "", "--porcelain --untracked-files --ignored", r"-u(?:no|normal|all)"),
    "diff": opt_spec(RUN_DIFF + "--cached --staged --merge-base", RUN_DIFF_VALUED, RUN_DIFF_OPTVAL, RUN_DIFF_STUCK),
    "log": opt_spec(RUN_DIFF + "--oneline --graph --decorate --no-decorate --all --branches --tags --remotes --merges "
                    "--no-merges --first-parent --follow --reverse --abbrev-commit --no-abbrev-commit -i "
                    "--regexp-ignore-case -E --extended-regexp -F --fixed-strings --all-match --invert-grep --source "
                    "--topo-order --date-order --author-date-order --left-right --cherry-pick --cherry "
                    "--ancestry-path --full-history --simplify-merges --boundary --no-walk --parents --children "
                    "--pretty",
                    RUN_DIFF_VALUED + "-n --max-count --skip --grep --author --committer --since --until --after "
                    "--before --date --glob --exclude",
                    RUN_DIFF_OPTVAL + "--pretty --format --decorate --branches --tags --remotes --min-parents "
                    "--max-parents",
                    RUN_DIFF_STUCK + r"|-[0-9]+|-n[0-9]+"),
    "switch": None, "checkout": None, "worktree": None,  # switch_family and git_options hold their lists
    # read-only forms (spec AC49); none of them takes a value that names a file or a program
    "branch": opt_spec("--show-current --list -a --all -r --remotes -v -vv --verbose --no-color"),
    "show": opt_spec(RUN_DIFF + "--oneline --abbrev-commit --no-abbrev-commit --no-notes --pretty", RUN_DIFF_VALUED,
                     RUN_DIFF_OPTVAL + "--pretty --format", RUN_DIFF_STUCK),
    "grep": opt_spec("-n --line-number -i --ignore-case -l --files-with-matches -L --files-without-match -w "
                     "--word-regexp -v --invert-match -I -a --text -h -H -F --fixed-strings -E --extended-regexp "
                     "-G --basic-regexp --no-color --heading --break --full-name -p --show-function -W "
                     "--function-context -q --quiet --cached --count --null -z",
                     "-e -A -B -C --max-depth", "", r"-[ABC][0-9]+|-[0-9]+|-n[ABC][0-9]+|-nA[0-9]+"),
    # --exclude-from/-X/-x/--exclude-per-directory read a file or take a pattern: left out
    "ls-files": opt_spec("-c --cached -o --others -m --modified -d --deleted -s --stage -z --exclude-standard "
                         "--full-name --error-unmatch --directory --no-empty-directory --deduplicate"),
    "rev-parse": opt_spec("--show-toplevel --verify -q --quiet --symbolic-full-name --is-inside-work-tree "
                          "--show-prefix --show-cdup --is-bare-repository --abbrev-ref --short", "", "--abbrev-ref --short"),
}
RUN_WORKTREE_LIST = opt_spec("--porcelain -v --verbose -z")
# `claude plugin eval`: anything else is refused (--mocks, --allow-real-servers, --keep-temp, --publish-report)
RUN_EVAL = opt_spec("--no-publish --trust-plugin --scaffold --no-scaffold --verbose --json --allow-tools "
                    "--disallow-tools",  # --json [path]; the two tool options take the words after them
                    "--ablation --case --tag --runs -j --concurrency --max-cost-usd --threshold --model --judge-model "
                    "--eval-dir --output-dir --report --json --allow-tools --disallow-tools")
# python3 -m pytest|unittest (the same lists as skills/projectrun/allow_rules.py: keep them in step)
RUN_TEST = {
    "pytest": opt_spec("-q -qq -v -vv -x -s -l --lf --ff --co --collect-only --no-header --no-summary --color",
                       "-k -m -n --maxfail --durations --tb --color", "", r"-r[A-Za-z]+"),
    "unittest": opt_spec("-v --verbose -q --quiet -f --failfast -b --buffer -c --catch --locals",
                         "-k -s --start-directory -p --pattern -t --top-level-directory --durations"),
}


def read_small(path):
    """The UTF-8 text of a regular file of at most 1 MB, or None (missing, unreadable, FIFO, too big, not UTF-8)."""
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
        try:
            if not stat.S_ISREG(os.fstat(fd).st_mode):
                return None
            with os.fdopen(fd, "rb", closefd=False) as f:
                data = f.read(MAX_SWITCH_FILE + 1)
        finally:
            os.close(fd)
        return data.decode("utf-8") if len(data) <= MAX_SWITCH_FILE else None
    except (OSError, UnicodeDecodeError):
        return None

class Run:
    """The project run the marker names: its run branch (from the folder name) and target branch (from its plan)."""

    def __init__(self, folder):
        folder = os.path.normpath(folder) if os.path.isabs(folder) else None
        name = os.path.basename(folder) if folder else ""
        self.branch = "projectrun/" + name if RUN_FOLDER.fullmatch(name) else None
        self.folder, self._target, self.transcript = folder, False, None  # transcript: the payload's transcript_path
        self.root = os.path.realpath(os.path.dirname(os.path.dirname(os.path.dirname(folder)))) if self.branch else None

    def target(self):
        if self._target is False:
            self._target = None
            index = read_small(os.path.join(self.folder, "index.md")) if self.branch else None
            plan = next((ln[len("Project plan:"):].strip() for ln in (index or "").split("\n")
                         if ln.startswith("Project plan:")), "")
            if plan and not os.path.isabs(plan):
                root = os.path.dirname(os.path.dirname(os.path.dirname(self.folder)))
                text = read_small(os.path.join(root, plan)) or ""
                m = next((m for ln in text.split("\n") for m in [TARGET_LINE.fullmatch(ln)] if m), None)
                self._target = m.group(1) if m else None
        return self._target

    def is_target(self, name):
        """True for the target branch, in any letter case or Unicode form: `git switch Main` checks out main where the
        file system ignores case."""
        a, b = (unicodedata.normalize("NFC", n or "").casefold() for n in (name, self.target()))
        return bool(b) and a == b

    def is_run_branch(self, name):
        """True for the run branch and for an item or task branch, <run branch>-<item>[-<task>]."""
        return bool(self.branch and name) and (name == self.branch or self.is_item_branch(name))

    def is_item_branch(self, name):
        start = (self.branch or "") + "-"
        return bool(self.branch) and name.startswith(start) and bool(RUN_NAMES.fullmatch(name[len(start):]))

    def allowed(self, name):
        return name is not None and (self.is_run_branch(name) or name == self.target())

    def resolve(self, path, cwd):
        """The physical path the shell would hand on for this word, or None when it cannot be known: a variable, a
        backtick, a glob or a brace expansion in it, a `~` form other than a home folder, or a relative path with no
        cwd."""
        if not path or RUN_SHELLISH.search(path):
            return None
        path = os.path.expanduser(path)
        if path.startswith("~") or not (cwd or os.path.isabs(path)):
            return None
        return os.path.realpath(os.path.join(cwd or "/", path))

    def inside(self, real):
        """True when the physical path is the project root or under it."""
        return bool(real and self.root) and (real == self.root or real.startswith(self.root + os.sep))

    def writable(self, real):
        """True when a run command may write the physical path: under the project root but not under a `.git`, not a
        `.claude/settings.json`, `.claude/settings.local.json` or `.claude/ordo`, not a CLAUDE.md (names compared in
        lower case: the file system may ignore case); or under a temp folder (/tmp, $TMPDIR)."""
        if not real:
            return False
        if self.inside(real):  # first: a project that lies in a temp folder keeps its protected paths
            parts = os.path.relpath(real, self.root).lower().split(os.sep)
            return ".git" not in parts and parts[-1] != "claude.md" and not any(
                a == ".claude" and b in ("settings.json", "settings.local.json", "ordo")
                for a, b in zip(parts, parts[1:]))
        return any(os.path.isabs(tmp) and real.startswith(os.path.realpath(tmp).rstrip(os.sep) + os.sep)
                   for tmp in ("/tmp", os.environ.get("TMPDIR", "")))

    def is_worktree(self, real):
        """True when the physical path is a folder right under <root>/.claude/worktrees, where Claude Code puts the
        helpers' worktrees."""
        return bool(real and self.root) and os.path.dirname(real) == os.path.join(self.root, ".claude", "worktrees")


def current_branch(folder):
    """The branch checked out in the work tree holding folder, read from git's files; None when unknown or detached."""
    if folder is None:
        return None
    d = folder
    while True:
        dot = os.path.join(d, ".git")
        if os.path.isdir(dot):
            gitdir = dot
            break
        if os.path.lexists(dot):
            text = read_small(dot) or ""
            if not text.startswith("gitdir:"):
                return None
            gitdir = os.path.join(d, text[len("gitdir:"):].strip())
            break
        parent = os.path.dirname(d)
        if parent == d:
            return None
        d = parent
    head = (read_small(os.path.join(gitdir, "HEAD")) or "").strip()
    return head[len("ref: refs/heads/"):] if head.startswith("ref: refs/heads/") else None


def amends(rest):
    """True when a git commit option before a bare `--` is --amend or a prefix of it from --am on (git takes any
    unique prefix of a long option)."""
    opts = rest[:rest.index("--")] if "--" in rest else rest
    return any(len(a) >= 4 and "--amend".startswith(a) for a in opts)


def switch_family(sub, rest, run):
    """run-target when git switch or checkout puts the target branch on the checkout, run-branch when it goes to or
    creates another branch the run may not use, else None. Fails closed: an option outside the short allowlist (any
    stuck, clustered or abbreviated form included) is refused."""
    quiet = ("-q", "--quiet")
    if sub == "checkout" and "--" in rest:
        k = rest.index("--")
        if k + 1 < len(rest):  # a path checkout: at most one tree-ish and quiet options before --
            before = rest[:k]
            return None if all(a in quiet or not a.startswith("-") for a in before) and \
                sum(not a.startswith("-") for a in before) <= 1 else "run-branch"
        rest = rest[:k]  # `<x> --` with no path after it is a switch to <x>
    create = ("-c", "--create") if sub == "switch" else ("-b",)
    alone = ("--detach", "--ignore-other-worktrees") if sub == "switch" else ()  # one of them, and no new branch
    new, pos, mode, i = None, [], None, 0
    while i < len(rest):
        a = rest[i]
        if a in create and new is None and i + 1 < len(rest):
            new = rest[i + 1]
            i += 1
        elif a in alone and mode is None:
            mode = a
        elif not a.startswith("-"):
            pos.append(a)
        elif a not in quiet + ("-m", "--merge"):
            return "run-branch"
        i += 1
    if mode != "--detach" and run.is_target(new if new is not None else pos[0] if len(pos) == 1 else None):
        return "run-target"
    if len(pos) > 1 or not all(run.allowed(p) for p in pos) or (mode and new is not None):
        return "run-branch"  # one branch at most: the one to go to, or the base of the new one
    if mode == "--ignore-other-worktrees":  # takes over the branch a helper left checked out, never another one
        return None if pos and run.is_item_branch(pos[0]) else "run-branch"
    return None if new is None or run.is_run_branch(new) else "run-branch"


def parse_opts(words, spec):
    """(ok, positionals) for the words after a subcommand against a closed option list (opt_spec); everything after a
    bare `--` is a positional. Not ok: an option that is not on the list, in any spelling, or a missing value."""
    flags, valued, optval, stuck = spec
    pos, i = [], 0
    while i < len(words):
        a = words[i]
        name, eq, _ = a.partition("=")
        if a == "--":
            return True, pos + words[i + 1:]
        if not a.startswith("-") or a == "-":
            pos.append(a)
        elif a in valued:
            i += 1
            if i >= len(words):
                return False, pos
        elif not (a in flags or (eq and name in valued | optval) or (stuck and stuck.fullmatch(a))):
            return False, pos
        i += 1
    return True, pos


def git_options(sub, rest, cwd, run):
    """run-option or run-path when the words after an allowed git subcommand hold an option off its closed list or a
    path the run may not use, else None."""
    if sub in ("switch", "checkout"):
        return None  # switch_family read every option
    if sub == "worktree":  # list only: Claude Code makes and removes the helpers' worktrees, in the sandbox git cannot
        return None if rest[:1] == ["list"] and parse_opts(rest[1:], RUN_WORKTREE_LIST) == (True, []) else "run-option"
    ok, pos = parse_opts(rest, RUN_GIT[sub])
    if not ok or (sub in ("log", "show") and any(a.startswith(("--pretty", "--format")) and "%G" in a for a in rest)):
        return "run-option"  # %G: the signature placeholders run gpg
    if sub == "branch" and pos and "--list" not in rest[:rest.index("--") if "--" in rest else len(rest)]:
        return "run-option"  # a name with no --list makes a branch
    if sub == "grep" and not any(a == "-e" for a in rest):
        pos = pos[1:]  # the pattern is text, not a path or a revision
    for p in pos:  # a revision or a path: a variable in it, or one that leaves the project, is refused (a glob
        # stays in the folder it is typed in, and git follows no symlink there)
        if RUN_SHELLISH.search(p.translate({42: None, 63: None, 91: None})) or (
                (p.startswith(("/", "~")) or ".." in p.split("/")) and not run.inside(run.resolve(p, cwd))):
            return "run-path"
    return None


def run_git(args, cwd, run, env=False):
    """The run-mode family of one git command (args: the words after `git`), or None. env: a NAME=value word stood
    before it (GIT_DIR, GIT_CONFIG_*, EDITOR, PAGER, HOME and PATH change what git loads and runs)."""
    dirs, i, bad, pager = [], 0, env, False
    while i < len(args):
        a = args[i]
        if a == "-C" and i + 1 < len(args):
            dirs.append(args[i + 1])
            i += 2
        elif args[i:i + 2] == RUN_PAGER and not pager:
            pager = True
            i += 2
        elif a in GIT_ARG_OPTS:
            bad = True
            i += 2
        elif a.startswith("-"):
            bad = bad or a not in RUN_GIT_GLOBAL
            i += 1
        else:
            break
    sub, rest = (args[i], args[i + 1:]) if i < len(args) else (None, [])
    for d in dirs:
        cwd = run_cd(cwd, d)
    if bad:
        cwd = None
    if sub == "push":
        return "run-push"
    if sub == "tag":
        return "run-tag"
    if sub == "commit" and amends(rest):
        return "run-amend"
    if sub in ("merge", "commit") and rest != ["--abort"]:  # `git merge --abort` only takes back a merge begun
        branch = current_branch(cwd)
        run_branch = run.is_run_branch(branch)
        if run.is_target(branch) or (sub == "commit" and branch and not run_branch and not run.target()):
            return "run-target"  # land.py lands; with no known target every branch but the run's may be it
        if sub == "merge" and not run_branch:
            return "run-merge"
    family = switch_family(sub, rest, run) if sub in ("switch", "checkout") else None
    if family:
        return family
    bad = bad or (pager and sub not in RUN_READ_ONLY)
    if bad or (sub is not None and sub not in RUN_GIT):
        return "run-option"  # an option before the subcommand, or a subcommand, that the run does not need
    if sub is None:
        return None  # a bare `git` word runs nothing
    if not run_repo(cwd, run):
        return "run-path"  # git would work outside the project's own repository, or where is unknown
    return git_options(sub, rest, cwd, run)


def run_repo(cwd, run):
    """True when git, started in cwd, finds the project's own repository: the first folder upwards with a `.git` is
    the root, or a worktree right under <root>/.claude/worktrees whose `.git` file points into <root>/.git/worktrees,
    and no folder on the way is a repository itself (HEAD, objects, refs). A planted repository brings its own
    config, so its own fsmonitor program."""
    d = run.resolve(".", cwd)
    while run.inside(d):
        dot = os.path.join(d, ".git")
        if os.path.lexists(dot):
            link = os.path.join(d, (read_small(dot) or "")[len("gitdir:"):].strip())
            return not os.path.islink(dot) and (d == run.root or (
                run.is_worktree(d) and (read_small(dot) or "").startswith("gitdir:")
                and os.path.dirname(os.path.realpath(link)) == os.path.join(run.root, ".git", "worktrees")))
        if all(os.path.lexists(os.path.join(d, n)) for n in ("HEAD", "objects", "refs")):
            return False
        d = os.path.dirname(d)
    return False


def run_cd(cwd, dest):
    """The folder a `cd <dest>` or `git -C <dest>` leads to from cwd, or None when it cannot be known (as resolve)."""
    dest = os.path.expanduser(dest)
    if not cwd or RUN_SHELLISH.search(dest) or dest.startswith("~") or dest == "-":
        return None
    return os.path.normpath(os.path.join(cwd, dest))


def run_helper(tokens):
    """True for a call of a run helper as the allow rules write it: python3 -I <plugin>/skills/projectrun/<x>.py."""
    return tokens[:2] == ["python3", "-I"] and len(tokens) > 2 and helper_path(tokens[2])


def helper_path(word):
    return word.endswith(".py") and os.path.dirname(os.path.normpath(word)) == RUN_HELPERS


def helper_args(script, args, cwd, run):
    """run-option or run-path when a run helper is called in a form the run does not need or on a path outside the
    run: the run folder argument must be the run's own folder, a file to scan, redact or quote must be one the run
    may write. None when the call is fine."""
    def is_run_folder(word):
        real = run.resolve(word, cwd)
        return bool(real and run.branch) and real == os.path.realpath(run.folder)

    sub = args[0] if args else None
    if script == "usage_capture.py":
        return None if args == ["read"] or (len(args) == 3 and args[:2] == ["read", "--max-age-minutes"]) \
            else "run-option"
    if script == "sandbox.py":  # reads only; write, list and remove are the launch's and the clean-up's
        return None if len(args) == 2 and sub in ("verify", "appeared") and run.resolve(args[1], cwd) == run.root \
            else "run-option"
    if script == "land.py" and sub in RUN_ONE_COPY[script]:
        if len(args) < 2 or not is_run_folder(args[1]):
            return "run-path"
        rest, to = args[2:], ["--target", run.target()]  # an unknown target (None) equals no word
        ok = {"task": len(rest) == 2 and RUN_ITEM.fullmatch(rest[0]) and RUN_ITEM.fullmatch(rest[1]),
              "prepare": len(rest) == 3 and RUN_ITEM.fullmatch(rest[0]) and rest[1:] == to,
              "finish": len(rest) == 5 and RUN_ITEM.fullmatch(rest[0]) and rest[3:] == to
              and all(RUN_HASH.fullmatch(h) for h in rest[1:3]),
              "run": rest == to}[sub]
        return None if ok else "run-option"
    if script == "start_check.py":  # a session opened under a stale marker must clear it: cleanup, check; genesis is the launch's
        if sub == "cleanup":
            return None if len(args) == 2 and run.resolve(args[1], cwd) == run.root else "run-option"
        if sub == "check":
            folder = run.resolve(args[2], cwd) if len(args) == 3 else None
            return None if run.resolve(args[1], cwd) == run.root and folder and os.path.dirname(folder) == os.path.join(
                run.root, "docs", "projectruns") else "run-option"
    if script == "run_files.py" and sub in ("park", "write", "roadmap-final"):  # the run's only way to write a root file
        if len(args) < 2 or not is_run_folder(args[1]):
            return "run-path"
        rest = args[2:]  # park <item> D-<n>, write <name> (text on stdin), roadmap-final: no free text on the line
        ok = {"park": len(rest) == 2 and RUN_ITEM.fullmatch(rest[0]) and re.fullmatch(r"D-[1-9][0-9]*", rest[1]),
              "write": len(rest) == 1 and re.fullmatch(r"report\.md|evals/[a-z0-9][a-z0-9-]{0,63}-[0-9]+\.comparison\.md", rest[0]),
              "roadmap-final": not rest}[sub]
        return None if ok else "run-option"
    if script == "audit.py" and sub in ("verify", "view", "copy", "blocks", "session"):  # path is the launch's
        if len(args) < 2 or not is_run_folder(args[1]):
            return "run-path"
        rest = args[2:]
        if sub == "copy":
            return None if len(rest) == 1 and RUN_ITEM.fullmatch(rest[0]) else "run-option"
        if sub == "blocks":  # [--agent <agent id>=<item>] ... [--limit <n>], each option and its value two words
            return None if len(rest) % 2 == 0 and all(
                (o == "--agent" and RUN_AGENT.fullmatch(v)) or (o == "--limit" and re.fullmatch(r"[1-9][0-9]{0,5}", v))
                for o, v in zip(rest[0::2], rest[1::2])) else "run-option"
        return None if not rest else "run-option"
    if script == "secret_scan.py" and sub in ("scan", "redact"):
        return None if all(run.writable(run.resolve(a, cwd)) for a in args[1:]) else "run-path"
    if (script, sub) in (("run_index.py", "set"), ("run_index.py", "read"), ("transcript_archive.py", "archive"),
                         ("transcript_archive.py", "verify"), ("decision_log.py", "append"),
                         ("decision_log.py", "add-commit")):
        if len(args) < 2 or not is_run_folder(args[1]):
            return "run-path"
        if sub == "archive":  # only the run session's own transcript and its helpers' (spec Assumption 5)
            own = os.path.realpath(run.transcript) if str(run.transcript).endswith(".jsonl") else None
            return None if own and all(real == own or real.startswith(own[:-6] + "/subagents/")
                                       for real in (run.resolve(a, cwd) or "" for a in args[3:])) else "run-path"
        if script != "decision_log.py":
            return None
        if sub == "add-commit":  # add-commit <run folder> D-<n> <hash>, no option
            return None if len(args) == 4 and re.fullmatch(r"D-[0-9]+", args[2]) and not args[3].startswith("-") \
                else "run-option"
        i = 2
        while i < len(args):  # every option takes one value; argparse takes a unique prefix of a name
            name, eq, value = args[i].partition("=")
            if not name.startswith("--") or len(name) < 3:
                return "run-option"
            if not eq:
                i += 1
                if i >= len(args):
                    return "run-option"
                value = args[i]
            if "--excerpt".startswith(name) and value != "-" and not run.writable(run.resolve(value, cwd)):
                return "run-path"
            i += 1
        return None
    return "run-option"  # init, start_check.py genesis, allow_rules.py add: the launch's, not the run's; allow_rules.py
    # remove in any form but the one run_check passes


def run_eval(args, cwd, run):
    """run-option or run-path for the words after `claude plugin eval`, else None: only options on the closed list,
    --no-publish among them, and every path it writes to (--json, --output-dir, --report, <target>/<eval dir>/results) one the run may write."""
    flags, valued = RUN_EVAL[0], RUN_EVAL[1]
    i, tools, local = 0, False, False
    while i < len(args):
        a = args[i]
        name, eq, value = a.partition("=")
        if not a.startswith("-"):  # the target; the words after --allow-tools are tool names, as eval reads them
            if not tools and (a == "init" or not run.writable(run.resolve(a, cwd))):
                return "run-option" if a == "init" else "run-path"
            i += 1
            continue
        tools = name in ("--allow-tools", "--disallow-tools")
        if a in flags and not eq:
            local = local or a == "--no-publish"
            if a == "--json" and i + 1 < len(args) and args[i + 1].endswith(".json"):
                i += 1
                if not run.writable(run.resolve(args[i], cwd)):
                    return "run-path"
        elif name in valued:
            if not eq:
                i += 1
                if i >= len(args):
                    return "run-option"
                value = args[i]
            if name in ("--json", "--output-dir", "--report") and not run.writable(run.resolve(value, cwd)):
                return "run-path"
            if name == "--eval-dir" and (os.path.isabs(value) or ".." in value.split("/") or value.startswith("~")
                                         or not run.writable(run.resolve(value, cwd))):
                return "run-path"
        else:
            return "run-option"
        i += 1
    return None if local else "run-option"  # without --no-publish eval publishes its report to claude.ai


def shell_runs(tokens):
    """True when the word after these is a command a shell runs: `bash -c` and its like, `bash <<<`, `eval`."""
    for j, t in enumerate(tokens):
        name, rest = os.path.basename(t), tokens[j + 1:]
        if name == "eval" or name in RUN_SHELLS and \
                (any(re.fullmatch(r"-\w*c", o) for o in rest) or all(o.startswith("-") for o in rest)):
            return True
    return False


def check_word(text, cwd, run, depth, strict):
    """The family of a word read as a command line. A `#` in it is a comment only for a shell that is given the word;
    the shell that expands the word runs a substitution after the `#` too, so such a word is also read without it."""
    family = check(text, depth) or run_check(text, cwd, run, depth, strict)
    if not family and "#" in text and ("$(" in text or "`" in text):
        text = text.replace("#", "_")
        family = check(text, depth) or run_check(text, cwd, run, depth, strict)
    return family


def run_words(tokens, text_from, cwd, run, depth, alone=False):
    """The family of a forbidden command among the words of one segment, wherever it stands: a word `git`, `rm` or
    `claude` starts a command, `python... -m pytest|unittest` a test run, a word with whitespace is a command line.
    Words from index text_from on are text (git's own arguments, a run helper's): only one holding `$(` or a
    backtick is read. alone: the segment is the whole call, with nothing around it (run_check)."""
    names, late = [os.path.basename(t) for t in tokens], None
    for i, t in enumerate(tokens):
        family = None
        if i >= text_from:
            if "$(" in t or "`" in t:
                family = check_word(t, cwd, run, depth + 1, False)
        elif names[i] == "git":
            if RUN_STDIN_ARGS.intersection(names[:i]):
                return "run-wrapped"
            family = check_segment(tokens[i:], depth) or \
                run_git(tokens[i + 1:], cwd, run, any(ENV_ASSIGN.match(w) for w in tokens[:i]))
        elif names[i] == "rm":
            family = check_segment(tokens[i:], depth)
        elif names[i] == "claude" and "plugin" in tokens[i + 1:] and "eval" in tokens[i + 1:]:
            family = run_eval(tokens[i + 3:], cwd, run) if alone and tokens[:3] == ["claude", "plugin", "eval"] \
                else "run-option"  # it runs outside the sandbox, so no other command, path or environment comes with it
        elif (t[2:] or "".join(tokens[i + 1:i + 2])) in RUN_TEST and t.startswith("-m") and \
                any(n.startswith("python") for n in names[:i]):  # -m pytest, -mpytest
            rest = tokens[i + (1 if t[2:] else 2):]
            family = None if parse_opts(rest, RUN_TEST[t[2:] or tokens[i + 1]])[0] else "run-option"
        elif helper_path(t):
            late = "run-option"  # a run helper behind other words: not the form the allow rules name
        elif tokens[i + 1:i + 2] and tokens[i + 1] in RUN_ONE_COPY.get(names[i], ()):
            family = "run-option"  # another copy of the script
        elif re.search(r"\s", t):
            line = RUN_STUCK_OPT.sub("", t)  # --split-string="git push", -S"git push": the string after the option
            family = check_word(line, cwd, run, depth + 1, shell_runs(tokens[:i]))
        if family:
            return family
    return late


def take_redirects(tokens):
    """The tokens of a run command with each redirection taken out of its word and put back as a tuple (target,):
    output (`> f`, `2>>f`, `&> f`, `<> f`) and input (`< f`). A file descriptor (`>&2`, `<&0`), an input process
    substitution and a heredoc's delimiter are no target; `>| f`, `>& f` and `>(command)` give the target "", which
    no check accepts; a here-string's text stays a word."""
    out, want = [], None
    for tok in tokens:
        if tok is SEP:  # after `>`: `>&2`, `>|file`, `>(command)`; after `<`: `<&0`, `<(command)`
            want = "sep" if want in ("file", "sep") else None
            out.append(tok)
            continue
        parts = RUN_REDIR.split(tok)
        if want and parts[0]:
            if want in ("file", "in") or (want == "sep" and not (parts[0].isdigit() or parts[0] == "-")):
                out.append((parts[0] if want != "sep" else "",))  # >|f, >&f, >(cmd): refused, no target is known
            if want != "sep":
                parts[0] = ""
            want = None
        if parts[0] and not (len(parts) > 1 and parts[0].isdigit()):
            out.append(parts[0])
        for op, rest in zip(parts[1::2], parts[2::2]):
            kind = {RIN: "in", RIN * 2: "drop", RIN * 3: "word"}.get(op, "file")  # <, <<, <<<; any other writes
            if not rest:
                want = None if kind == "word" else kind
            elif kind in ("file", "in"):
                out.append((rest,))
            elif kind == "word":
                out.append(rest)
    return out


# a here-document operator whose delimiter the shell and split_heredocs read alike; what the shell runs or joins in a
# body with a bare delimiter; the opening of a git message given as "$(cat <<'X' ...)"
RUN_HEREDOC = re.compile(r"""<<(-?)[ \t]*(?:'([^'\n\\$`]+)'|"([^"\n\\$`]+)"|(\\?)([A-Za-z_][A-Za-z0-9_]*))(?=[ \t\n;&|<>]|$)""")
RUN_LIVE_BODY = re.compile(r"\\\n|`|\$[({\[]")
RUN_GIT_TEXT = re.compile(r"""(?:^|[;&|\n])[ \t]*git[ \t]+(?:commit|merge)[ \t](?:[^;&|\n'"]|'[^'\n]*'|"[^"\n\\$`]*")*"$""")
# substitutions whose end the shell and tokenize surely agree on: backticks, `${...}` and `$[...]` with no quote, escape
# or comment in them (single quotes with no backtick apart), and a `[...]` that is no test command
RUN_TICKS = re.compile(r"`(?:[^`\\'\"#\r]|'[^`'\"\r]*')*`")
RUN_BRACES = {"": re.compile(r"""\$\{[^\s"'\\`{}$()<>|&;]*\}"""),
              '"': re.compile(r"""\$\{[^\s|"'\\`{}$][^"'\\`{}$]*\}|\$\[[^"'\\`$\]]*\]""")}
RUN_PLAIN = re.compile(r"""\"[^\s;&|<>()#"'`\\]*\"""")  # one word in double quotes that means the same without them
RUN_BRACKET = re.compile(r"""\[[^\]\s;&|<>()#"'`\\$]*\]""")


def substitution_end(cmd, i):
    """The index after the `$(...)` that starts at index i inside double quotes, or None when the shell and tokenize may
    not agree where it ends or what it says: `case`, an escape that double quotes drop, or a double quote but around
    one plain word ("$(dirname "$0")"). The text itself is read later, as a command of its own: a quote, backtick or
    comment that the end found here cuts is refused there."""
    start, i, depth = i, i + 1, 0
    while i < len(cmd):
        c = cmd[i]
        plain = RUN_PLAIN.match(cmd, i) if cmd[i - 1] != "$" else None
        if plain:
            i = plain.end()
            continue
        if c == '"' or (c == "\\" and cmd[i + 1:i + 2] in tuple('"\\$`')):
            return None
        if c == "'":
            i = cmd.find("'", i + 1)
            if i < 0:
                return None
        elif c in "()":
            depth += 1 if c == "(" else -1
            if not depth:
                return None if re.search(r"\bcase\b", cmd[start:i]) else i + 1
        i += 2 if c == "\\" else 1
    return None


def heredoc_end(cmd, at, m):
    """The index after the closing line of the here-document of match m (RUN_HEREDOC) whose body starts at index at, or
    None: no closing line, or a body the shell runs or joins lines of."""
    word, i = m.group(2) or m.group(3) or m.group(5), at
    while i < len(cmd):
        end = cmd.find("\n", i) if "\n" in cmd[i:] else len(cmd)
        if (cmd[i:end].lstrip("\t") if m.group(1) else cmd[i:end]) == word:
            bare = m.group(5) and not m.group(4)
            return None if bare and RUN_LIVE_BODY.search(cmd[at:i]) else end + 1
        i = end + 1
    return None


def read_command(cmd):
    """(the command with its continued lines joined, the same without its here-document bodies), read as the shell
    reads it, or None when it is not sure that bash, zsh and the guard read it alike. A backslash at a line end joins,
    but not in single quotes, a comment or a here-document, nor when it is escaped itself. Refused: a carriage return
    outside quotes, in a comment too (part of a word for the shell, a blank for tokenize), a NUL, $'...' and $"...",
    bash 5.3's `${ cmd; }`, a substitution whose end is not sure, a comment in parentheses. In a command of several
    lines with a `<<` also what split_heredocs would drop wrongly (it takes a `<<X` in quotes or a comment for an
    operator, and the shell then runs the lines it dropped), and every unquoted `(`, `[` other than the test command and
    substitution, but for a git message "$(cat <<'X' ...)", whose text becomes `$_`."""
    if REDIR in cmd or RIN in cmd:
        return None
    heredoc = "\n" in cmd and "<<" in cmd.replace("\\\n", "")
    i, quote, opened, waiting, depth = 0, "", 0, [], 0
    fresh = True  # at the start of a word: only there `#` starts a comment
    out, whole = [], []  # out: the result; whole: with the git messages' `$(cat <<X`

    def put(text):
        out.append(text)
        whole.append(text)

    while i < len(cmd):
        c, two = cmd[i], cmd[i:i + 2]
        end = None  # the end of a piece taken as it is
        if two == "\\\n" and quote != "'":
            if cmd[i - 1:i] in ("<", "$"):
                return None
            cmd = cmd[:i] + cmd[i + 2:]
            continue
        if quote == "'":
            quote = "" if c == quote else quote
        elif c == "\\":
            if two[1:] == "\r" and not quote:
                return None
            end, fresh = i + 2, False
        elif c == "`" or two in ("${", "$[") or (quote and two == "$("):
            if heredoc:
                m = RUN_HEREDOC.match(cmd, i + 6) if quote and cmd.startswith("$(cat <<", i) else None
                body = heredoc_end(cmd, m.end() + 1, m) if m and cmd[m.end():m.end() + 1] == "\n" else None
                close = re.compile(r"[ \t]*\)").match(cmd, body) if body else None
                if not close or opened != i - 1 or not RUN_GIT_TEXT.search(cmd[:i]):
                    return None
                out.append("$_")
                whole.append(cmd[i:m.end() + 1] + close.group())
                i = close.end()
                continue
            if two == "$(":
                end = substitution_end(cmd, i)
            else:
                m = (RUN_TICKS if c == "`" else RUN_BRACES[quote]).match(cmd, i)
                end = m and m.end()
            if not end:
                return None
            fresh = False
        elif quote:
            quote = "" if c == quote else quote
        elif c in "'\"":
            quote, opened = c, i
        elif c == "\r" or two in ("$'", '$"'):
            return None
        elif c in "()":
            if heredoc and c == "(":
                return None
            depth = max(0, depth + (1 if c == "(" else -1))
        elif fresh and not heredoc and cmd.startswith("[[ ", i):
            end, fresh = i + 2, False
        elif c == "[" and not (fresh and two in ("[ ", "[\t")):
            if heredoc or not RUN_BRACKET.match(cmd, i):
                return None
        elif c == "#" and (fresh or cmd[i - 1:i] in ("<", ">")):
            end = cmd.find("\n", i)
            end = len(cmd) if end < 0 else end
            if depth or not fresh or "\r" in cmd[i:end]:
                return None
        elif heredoc and cmd.startswith("<<<", i):
            end, fresh = i + 3, False
        elif heredoc and two == "<<":
            m = RUN_HEREDOC.match(cmd, i)
            if not m:
                return None
            waiting.append(m)
            end, fresh = m.end(), False
        elif c == "\n" and waiting:
            at = i + 1
            for m in waiting:
                at = heredoc_end(cmd, at, m)
                if at is None:
                    return None
            waiting = []
            if at > len(cmd):
                break  # the last closing line ends the command
            i = at - 1  # that line's own newline
        if end:
            put(cmd[i:end])
            i = end
            continue
        put(cmd[i])
        fresh = not quote and cmd[i] in " \t\n;&|()"
        i += 1
    text = "".join(out)
    return None if waiting or (heredoc and "".join(whole) != split_heredocs(cmd)[0]) else (cmd, text)


HELPER_CALL = re.compile(r"python3\s+-I\s+(\S+\.py)")


def unquoted_helper_heredoc(cmd):
    """True when a run helper is fed a here-document whose delimiter is not quoted: the shell would run `...` and
    $(...) in the body, and the body is not read here (split_heredocs drops it), so the run quotes the delimiter."""
    for line in cmd.split("\n"):
        for m in HEREDOC.finditer(line):
            if (m.start() > 0 and line[m.start() - 1] == "<") or m.group(2) or m.group(3) or "\\" in m.group(0):
                continue  # here-string, or a quoted delimiter ('X', "X", \X)
            call = HELPER_CALL.search(line[:m.start()])
            if call and helper_path(call.group(1)):
                return True
    return False


def run_check(cmd, cwd, run, depth=0, strict=True):
    """The run-mode family of a command (push, tag, amend, merge or switch outside the run, an option, subcommand or
    path off the run's closed lists, or one of the four families behind a wrapper or in a quoted string), or None.
    strict: a shell runs cmd. Otherwise it is a word that may be only text (a pattern, a test ID): when it cannot be
    read, it is refused only for what RUN_RAW names."""
    if depth == 0 and run.root and cmd.strip() == "python3 -I %s/allow_rules.py remove %s" % (RUN_HELPERS, run.root):
        return None  # it runs outside the sandbox: this text only, the one sandbox.py excludes; helper_args refuses all else
    if unquoted_helper_heredoc(cmd):
        return "run-option"
    read = read_command(cmd)
    if read is None:
        return "run-unparsed" if strict or RUN_RAW.search(cmd.replace("\\\n", "")) else None
    joined, cleaned = read
    if joined != cmd:  # judged as the shell joins its lines
        family = check(joined, depth) or ("run-option" if unquoted_helper_heredoc(joined) else None)
        if family:
            return family
    shell_bodies = split_heredocs(joined)[1]
    try:
        raw = tokenize(cleaned, REDIR + RIN) if depth <= MAX_DEPTH else None
    except ValueError:
        raw = None
    tokens = None if raw is None else take_redirects(raw)
    if tokens is None:
        return "run-unparsed" if RUN_RAW.search(cleaned) else None
    alone = depth == 0 and not any(t is SEP or REDIR in t or RIN in t or "$(" in t or "`" in t for t in raw)
    segment, family = [], None
    for tok in tokens + [SEP]:
        if tok is not SEP:
            segment.append(tok)
            continue
        words, targets, segment = [w for w in segment if isinstance(w, str)], [w[0] for w in segment if isinstance(w, tuple)], []
        seg = strip_prefixes(words)
        name, args = (os.path.basename(seg[0]), seg[1:]) if seg else ("", [])
        before = len(words) - len(seg)
        usage = 3 if words[:3] == ["env", "-u", "ORDO_USAGE_NOW"] else 0  # the allow rule of usage_capture.py read
        if name == "git":  # the looked-through prefix is read in full; git and its own words are text
            family = run_words(words, before, cwd, run, depth) or \
                run_git(args, cwd, run, any(ENV_ASSIGN.match(w) for w in words[:before]))
        elif run_helper(words[usage:]):
            family = run_words(words, 0, cwd, run, depth) or \
                helper_args(os.path.basename(words[usage + 2]), words[usage + 3:], cwd, run)
        else:
            family = run_words(words, len(words), cwd, run, depth, alone)
        if not family and not all(t in ("/dev/null", "/dev/stdin", "/dev/stdout", "/dev/stderr")
                                  or run.writable(run.resolve(t, cwd)) for t in targets):
            family = "run-path"
        if name == "cd":
            cwd = run_cd(cwd, next((a for a in args if not a.startswith("-") or a == "-"), "~"))
        elif name in ("pushd", "popd"):
            cwd = None
        if family:
            return family
    for body in shell_bodies:
        family = family or run_check(body, cwd, run, depth + 1)
    return family
