#!/usr/bin/env python3
"""Trial (ordo plugin, /ordo:projectrun): do the test commands and a commit work inside the run's sandbox?

    python3 -I start_check.py trial <project-root> <run-folder> [--command "<test command>"] ...
        [--already-failing "<one of them>"] ... [--minutes <n>]

--command as allow_rules.py takes it; --already-failing matters on a restart only (below); --minutes (default 30, a
fraction is allowed) is the limit for the whole trial. No command runs in Claude Code's sandbox without a model on macOS
or Linux, so the trial costs one short model session. It writes the settings file the run gets (sandbox.py; .claude/skills is made when missing, as the launch does), starts
    claude -p <prompt> --worktree ordo-trial-<hex> --settings <file> --model sonnet --permission-mode dontAsk
        --allowedTools "Bash(python3 -I <this folder>/trial.py <job folder>)"
in the project root with stdin closed, and waits for the result file that one command leaves in the session's worktree.
What the session says is never read as a result. The file counts only with the mark that the job's token gives its content
(an HMAC). The token is in the job file alone, which the command deletes before it runs anything of the project, and
never in the result, so no script the trial runs can write or change a result (a process that was already watching
before the trial could). Whatever else is at the result's place ends the trial, refused.

Inside (trial.py <job folder>, in the session's worktree): `git switch --detach <target>`, `sandbox.py verify`, then each
test command, one that fails a second time, then one commit that no branch holds. A failed switch or verify ends it.

At the first launch a command that failed twice inside runs once more here, outside the sandbox, in the same worktree. On
a restart it does not: the run may have changed it since, and nothing the run can change may run outside. A restart: the
launch record (sandbox.py) names this run folder or cannot be read, or the run folder has an audit-chain.txt, which each
launch writes. Output, exit 0 without and 2 with a `refused:` line:
    already failing: <command>                    first launch: fails outside too; restart: named with --already-failing.
                                                  No reason to refuse
    refused: <command>: <what was blocked>        first launch: passes outside. The lines of its output that speak of a
                                                  block, else its last lines
    refused: <command>: <the same> (not tried outside the sandbox, ...)        restart, with what the user can do
    refused: git commit: <git's message>
    refused: <anything else that kept the trial from proving the sandbox: no result, verify failed, the limit, a signal>
    ok: trial passed
Quoted output has its escape codes taken out, is then redacted (secret_scan.py), cut and one line long.

On every exit, a signal (TERM, INT, HUP) included, it stops every process the trial started, then removes its worktree,
branch, settings file, job folder and the folders it made; what it cannot remove, or a process list (`ps`) that never
came, is a `refused:` line. After a SIGKILL
`start_check.py cleanup` takes the settings file out; the worktree and the branch, named ordo-trial-<hex>, stay. Claude
Code's own records of the session (its transcript in ~/.claude) stay too.

Standard library plus allow_rules.py, land.py, sandbox.py, secret_scan.py and start_check.py (same folder); spawns `claude`,
`git`, `ps`, bash with the test commands, and what sandbox.py spawns.
"""
import hmac
import json
import os
import re
import secrets
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import threading
import time

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import allow_rules  # noqa: E402
import land  # noqa: E402
import sandbox  # noqa: E402
import secret_scan  # noqa: E402
import start_check  # noqa: E402

RESULT = ".ordo-trial-result.json"  # in the session's worktree, the one place that is writable there for certain
TAIL = 65536  # bytes of output kept
WIDTH = 300  # characters of output quoted
POLL = 0.2  # seconds
BLOCKED = re.compile(r"not permitted|permission denied|read-only file system|sandbox|blocked by|could not resolve|"
                     r"connection refused|network is unreachable", re.IGNORECASE)
# terminal codes: a colour or cursor code (a control character in it, a line's end too, does not end it), a title or link,
# any other escape, then every control character that is left but tab and line ends
CODES = re.compile(rb"(?:\x1b\[|\xc2\x9b)[\x00-\x1a\x1c-\x1f0-?]*[ -/]*[@-~]|\x1b[\]PX^_][^\x07\x1b]*(?:\x07|\x1b\\)|"
                   rb"\x1b[ -/]*[0-~]?|[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")
PROMPT = ("Run exactly this one shell command with the Bash tool, once, in the foreground, and do nothing else: load no skill, "
          "read no file, change no word of it. It can take many minutes. When it has ended, answer with the word done.\n\n%s")


class Program:
    """A running program with its output: the last TAIL bytes of stdout and stderr together."""

    def __init__(self, argv, cwd, own_session, **kw):
        self.p = subprocess.Popen(argv, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  start_new_session=own_session, **kw)
        self.tail, self.cut = b"", False
        self.reader = threading.Thread(target=self.read, daemon=True)
        self.reader.start()
        self.pids, self.groups = {self.p.pid}, {self.p.pid}

    def read(self):
        for chunk in iter(lambda: self.p.stdout.read1(TAIL), b""):
            data = self.tail + chunk
            self.cut = self.cut or len(data) > TAIL
            self.tail = data[-TAIL:]

    def look(self):
        """Note every process that came from this one: its children's children and all of their process groups, so that one
        whose parent has ended is still known. Needs calls while they run. False, and nothing is forgotten, when there is
        no list of the processes. `ps` has a session of its own, so a signal to the trial's group does not cut it."""
        try:
            r = subprocess.run(["ps", "-A", "-o", "pid=,ppid=,pgid=,stat="], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                               stderr=subprocess.DEVNULL, start_new_session=True, timeout=5)
            rows = [line.split() for line in r.stdout.decode("ascii", "replace").split("\n")]
            rows = [(int(a[0]), int(a[1]), int(a[2])) for a in rows if len(a) >= 4 and not a[3].startswith("Z")]
        except (OSError, ValueError, subprocess.SubprocessError):
            return False
        if r.returncode or os.getpid() not in [pid for pid, _, _ in rows]:
            return False
        self.pids &= {pid for pid, _, _ in rows}
        self.groups &= {group for _, _, group in rows}
        size = -1
        while size != len(self.pids):
            size = len(self.pids)
            for pid, parent, group in rows:
                if (parent in self.pids or group in self.groups) and pid != os.getpid():
                    self.pids.add(pid)
                    self.groups.add(group)
        return True

    def stop(self):
        """End it and every process noted: None when a list shows that none is left, else what to say."""
        for _ in range(5):  # what it started last is only known from a list made before it ends
            if self.look():
                break
        if self.p.poll() is None:
            self.p.terminate()
            try:
                self.p.wait(3)
            except subprocess.TimeoutExpired:
                pass
        for _ in range(30):
            listed = self.look()
            if self.p.poll() is not None:
                self.pids.discard(self.p.pid)  # its number may be another's by now
                if listed and not self.pids:
                    return None
            for kill, numbers in ((os.kill, self.pids), (os.killpg, self.groups)):
                for number in numbers:
                    try:
                        kill(number, signal.SIGKILL)
                    except OSError:
                        pass
            time.sleep(0.1)
        return ("a process of the trial could not be stopped" if listed else
                "the trial's processes could not be listed (ps), so one may still run")

    def said(self):
        """What to quote of its output, on one line."""
        self.reader.join(2)  # a process left behind may hold the pipe open
        data = CODES.sub(b"", self.tail)  # first, or a code inside a secret would hide it from the scan
        if self.cut:  # the first line may be a part of a secret
            data = data.partition(b"\n")[2]
        text = secret_scan.redact(data, secret_scan.find(data)).decode("utf-8", "replace")
        lines = [x.strip() for x in re.split(r"[\r\n]+", text) if x.strip()]
        quote = land.show(" | ".join(([x for x in lines if BLOCKED.search(x)] or lines)[-3:]))
        return quote[:WIDTH] + ("..." if len(quote) > WIDTH else "")


# ---------------------------------------------------------------- inside the sandbox

def ran(argv):
    """None when the program passes, else what to quote."""
    program = Program(argv, None, False)
    code = program.p.wait()
    return None if code == 0 else program.said() or "exit code %d, no output" % code


def inside(folder):
    """The one command of the session: do the trial's steps and write the result file."""
    path = os.path.join(folder, "job.json")
    job = start_check.read_json(path)[0]
    try:
        os.unlink(path)  # it holds the token, and everything from here on may run the project's code
    except OSError as e:
        print("trial: job.json could not be deleted (%s), nothing was run" % e.strerror)
        return 1
    if os.path.realpath(os.getcwd()) != job["worktree"]:
        print("trial: not in the trial's worktree %s" % job["worktree"], file=sys.stderr)
        return 1
    result = {"switch": ran(["git", "switch", "--detach", job["target"]])}
    if result["switch"] is None:
        result["verify"] = ran([sys.executable, "-I", os.path.join(HERE, "sandbox.py"), "verify", job["root"]])
        if result["verify"] is None:
            result["commands"] = [ran(shell(c)) and ran(shell(c)) for c in job["commands"]]
            result["commit"] = ran(["git", "commit", "--allow-empty", "-m", "ordo trial"])
    text = json.dumps(result)
    start_check.write_settings(os.path.join(job["worktree"], RESULT),
                               {"mark": mark(job["token"], text), "result": text}, True, 0o600)
    print("trial: finished")
    return 0


def shell(command):
    return ["bash", "-c", command]


def mark(token, text):
    return hmac.new(token.encode("ascii"), text.encode("utf-8"), "sha256").hexdigest()


# ---------------------------------------------------------------- outside

class Stopped(Exception):
    pass


def launched_before(root, run):
    """True when the run may have changed the project already; also when that cannot be told."""
    if os.path.lexists(os.path.join(run, "audit-chain.txt")):
        return True
    try:
        return start_check.read_json(sandbox.launch_path(root))[0]["run"] == os.path.realpath(run)
    except FileNotFoundError:
        return False
    except (OSError, ValueError, LookupError, TypeError):
        return True


class Trial:
    def __init__(self, root, run, target, commands, known, minutes):
        self.root, self.run, self.target, self.minutes = root, run, target, minutes
        self.commands, self.known = commands, known  # known: named as already failing
        self.restart = launched_before(root, run)
        self.name = "ordo-trial-" + secrets.token_hex(6)
        self.worktree = os.path.join(root, ".claude", "worktrees", self.name)
        self.end = time.monotonic() + float(minutes) * 60
        self.signal = None  # set by the handler; read between steps, so nothing is ever left half noted
        self.programs, self.made, self.job = [], [], None

    def caught(self, number, _frame):
        self.signal = signal.Signals(number).name

    def check(self):
        if self.signal:
            raise Stopped("the trial was stopped (%s)" % self.signal)
        if time.monotonic() > self.end:
            raise Stopped("the trial did not end within %s minutes: give it more with --minutes" % self.minutes)

    def start(self, argv, cwd, until=None, **kw):
        """Run a program outside until it ends or the file `until` is there."""
        self.check()
        program = Program(argv, cwd, True, **kw)
        self.programs.append(program)
        while True:
            program.look()
            ended = program.p.poll() is not None
            if ended or (until and os.path.lexists(until)):
                return program
            self.check()
            time.sleep(POLL)

    def note_folders(self):
        """Remember which folders the trial makes, itself or through Claude Code."""
        claude = os.path.join(self.root, ".claude")
        box = os.path.dirname(sandbox.settings_path(self.root))
        above = [os.path.dirname(os.path.dirname(box)), os.path.dirname(box), box]
        self.made = [f for f in above + [claude, os.path.join(claude, "skills"), os.path.join(claude, "worktrees")]
                     if not os.path.lexists(f)]

    def session(self):
        """The result of the session; Stopped when there is none that counts."""
        os.makedirs(os.path.join(self.root, ".claude", "skills"), exist_ok=True)
        _, problems = sandbox.make(self.root, self.run)
        if problems:
            raise Stopped(*problems)
        # a temp folder the sandbox lets the session write in, whatever TMPDIR says here: it must delete the job file
        temp = sandbox.temp_folders(sys.platform)
        self.job = os.path.realpath(tempfile.mkdtemp(prefix="ordo-trial-", dir=temp[0]))
        command = "python3 -I %s %s" % (os.path.join(HERE, "trial.py"), self.job)
        if not allow_rules.PLAIN.fullmatch(self.job):
            raise Stopped("the temp folder path %s is not plain (letters, digits and ._/@+~- only)" % self.job)
        token = secrets.token_hex(16)
        start_check.write_settings(os.path.join(self.job, "job.json"), {
            "token": token, "root": self.root, "worktree": self.worktree, "target": self.target,
            "commands": self.commands}, True, 0o600)
        limit = str(int(float(self.minutes) * 60000))
        env = dict(os.environ, BASH_DEFAULT_TIMEOUT_MS=limit, BASH_MAX_TIMEOUT_MS=limit)
        env.pop(start_check.MARKER, None)
        path = os.path.join(self.worktree, RESULT)
        claude = self.start(["claude", "-p", PROMPT % command, "--worktree", self.name, "--settings",
                             sandbox.settings_path(self.root), "--model", "sonnet", "--permission-mode", "dontAsk",
                             "--allowedTools", "Bash(%s)" % command], self.root, until=path, env=env)
        try:
            found = start_check.read_json(path)[0]
            text = found["result"]
            genuine = hmac.compare_digest(found["mark"].encode("utf-8"), mark(token, text).encode("ascii"))
        except FileNotFoundError:
            said = claude.said()
            raise Stopped("the trial session left no result (claude ended with exit code %d)%s"
                          % (claude.p.returncode, ": " + said if said else ""))
        except (OSError, ValueError, LookupError, TypeError, AttributeError):  # a folder, a link, no JSON, no mark
            genuine = False
        finally:
            claude.stop()
        if not genuine:
            raise Stopped("the trial's result is not this trial's")
        return json.loads(text)

    def judge(self, result):
        """(commands that fail anywhere, problems) from the session's result."""
        if result["switch"] is not None:
            return [], ["git switch --detach %s: %s" % (self.target, result["switch"])]
        if result["verify"] is not None:
            return [], ["the sandbox is not in effect: %s" % result["verify"]]
        failing, problems = [], []
        if len(result["commands"]) != len(self.commands):
            raise ValueError("another number of commands")
        if result["commit"] is not None:
            problems.append("git commit: %s" % result["commit"])
        for command, said in zip(self.commands, result["commands"]):
            if said is not None and self.restart:
                if command in self.known:
                    failing.append(command)
                else:
                    problems.append("%s: %s (not tried outside the sandbox, because the run may have changed it: run it "
                                    "yourself, and when it fails there too, start again with --already-failing \"%s\")"
                                    % (command, said, command))
            elif said is not None:
                outside = self.start(shell(command), self.worktree)
                outside.stop()
                if outside.p.returncode == 0:
                    problems.append("%s: %s" % (command, said))
                else:
                    failing.append(command)
        return failing, problems

    def git(self, *args):
        """git's output, or None when it fails. In a session of its own: a signal to the trial's group must not cut it."""
        try:
            r = subprocess.run(["git", *args], cwd=self.root, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                               stderr=subprocess.DEVNULL, start_new_session=True, timeout=120)
        except (OSError, subprocess.SubprocessError):
            return None
        return os.fsdecode(r.stdout) if r.returncode == 0 else None

    def folders(self):
        """The worktrees of the trial, wherever Claude Code made them."""
        listed = (self.git("worktree", "list", "--porcelain", "-z") or "").split("\0")
        return [x[len("worktree "):] for x in listed if x.startswith("worktree ") and self.name in x]

    def branches(self):
        return [b for b in (self.git("for-each-ref", "--format=%(refname:short)", "refs/heads") or "").split("\n") if self.name in b]

    def clean(self):
        """Take everything away again: a line for each thing that stays."""
        left = list(dict.fromkeys(filter(None, [p.stop() for p in self.programs])))
        for folder in {self.worktree, *self.folders()}:
            if not os.path.lexists(folder) and folder not in self.folders():
                continue
            self.git("worktree", "unlock", folder)
            self.git("worktree", "remove", "--force", "--force", folder)
            if os.path.lexists(folder):
                remove_tree(folder)
                self.git("worktree", "remove", "--force", "--force", folder)
            if os.path.lexists(folder):
                left.append("the trial's worktree %s could not be removed" % folder)
        for branch in self.branches():
            self.git("branch", "-D", branch)
        left += ["the trial's branch %s could not be removed" % b for b in self.branches()]
        try:
            sandbox.drop(self.root)
        except OSError:
            left.append("the trial's settings file %s could not be removed" % sandbox.settings_path(self.root))
        if self.job:
            remove_tree(self.job)
            if os.path.lexists(self.job):
                left.append("the trial's job folder %s could not be removed" % self.job)
        for folder in reversed(self.made):
            try:
                os.rmdir(folder)
            except OSError:
                pass  # not made after all, or something else is in it by now
        return left


def remove_tree(top):
    """Delete a folder, write-protected ones in it included."""
    def open_up(path):
        if not os.path.islink(path):
            try:
                os.chmod(path, stat.S_IRWXU)
            except OSError:
                pass

    open_up(top)
    for folder, dirs, _ in os.walk(top):
        for d in dirs:
            open_up(os.path.join(folder, d))
    shutil.rmtree(top, ignore_errors=True)


def trial(root, run, commands, known, minutes):
    root = os.path.realpath(root)
    others = [c for c in known if c not in commands]
    if others:
        return sandbox.refuse(["--already-failing %r is not one of the --command values" % c for c in others])
    try:
        allow_rules.rules(root, run, commands)
        target = land.read_run(root, run)[1]
    except (allow_rules.Refused, land.Failure) as e:
        return sandbox.refuse([str(e)])
    if not target:
        return sandbox.refuse(["no target branch: the project plan has no \"Target branch: <branch>\" line"])
    problems = sandbox.home_problems(root)
    if problems:
        return sandbox.refuse(problems)
    if any(os.path.lexists(p) for p in (sandbox.settings_path(root), start_check.record_path(root))):
        return sandbox.refuse(["a run's rules or sandbox settings are still there: when no run is going, take them out with "
                               "start_check.py cleanup"])
    t = Trial(root, run, target, commands, known, minutes)
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, t.caught)
    t.note_folders()
    failing = []
    try:
        failing, problems = t.judge(t.session())
    except Stopped as e:
        problems = list(e.args)
    except OSError as e:
        problems = ["the trial could not run: %s" % e]
    except Exception as e:  # fail closed: whatever happened, nothing was proven
        problems = ["the trial's result cannot be read (%s)" % type(e).__name__]
    finally:
        left = t.clean()
    if t.signal and not problems:  # it came after the last step
        problems = ["the trial was stopped (%s)" % t.signal]
    for command in failing:
        print("already failing: %s" % command)
    if problems + left:
        return sandbox.refuse(problems + left)
    print("ok: trial passed")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("trial: run it as start_check.py trial (this form is for the trial's own session)", file=sys.stderr)
        sys.exit(2)
    sys.exit(inside(sys.argv[1]))
