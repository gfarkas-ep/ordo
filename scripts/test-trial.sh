#!/bin/bash
# Tests for the trial of plugins/ordo/skills/projectrun/start_check.py (trial.py). Free: temp folder per case, no network, no
# model, no real claude.
# Seam: script argv + HOME + a real git repository + a fake `claude` on the PATH that acts as the session -> stdout, exit
# code, what claude was given, and the files, branches and processes left behind. Misses: what the real Claude Code does
# with the command line and the settings file (a live run).
# The tests run a copy of the skill folder whose `sandbox.py verify` is a stub (sandboxed when FAKE_BOX=1), since the home
# folder here lies in a temp folder and Linux has no sandbox to use; the last part uses a real macOS sandbox. Everything
# else of the copy is the shipped code. Set PROJECTRUN_SKILL=<folder> to test another copy.
# The three independent parts run at the same time, each with a work folder of its own.
set -u

if [ $# -eq 0 ]; then
  logs=$(mktemp -d "${TMPDIR:-/tmp}/trial-logs.XXXXXX") || exit 2
  bash "$0" 1 > "$logs/1" 2>&1 & one=$!
  bash "$0" 2 > "$logs/2" 2>&1 & two=$!
  bash "$0" 3 > "$logs/3" 2>&1 & three=$!
  rc=0; wait $one || rc=1; wait $two || rc=1; wait $three || rc=1
  grep -hv '^part ' "$logs/1" "$logs/2" "$logs/3"
  sums=$(cat "$logs/1" "$logs/2" "$logs/3" | sed -n 's/^part [123]: \([0-9]*\) passed, \([0-9]*\) failed$/\1 \2/p' | awk '{p += $1; f += $2} END {if (NR == 3) print p " passed, " f " failed"}')
  rm -rf "$logs"
  [ -n "$sums" ] || { echo "test-trial: a part did not finish" >&2; exit 1; }
  echo "test-trial: $sums"
  exit $rc
fi
part=$1

root=$(cd "$(dirname "$0")/.." && pwd -P)
skill=${PROJECTRUN_SKILL:-$root/plugins/ordo/skills/projectrun}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/trial-test.XXXXXX")
work=$(cd "$work" && pwd -P)
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ -e "$work/this-is-trial-test" ]; then
    [ -f "$work/pids" ] && while read -r p; do kill -9 "$p" 2>/dev/null; done < "$work/pids"
    chmod -R u+rwx "$work"
    rm -rf "$work"
  fi
}
: > "$work/this-is-trial-test"
trap cleanup EXIT
[ "$(uname -s)" != Linux ] || unset TMPDIR  # sandbox.py refuses a TMPDIR that holds the home folder, which lies in $work

for c in python3 git shasum ps; do command -v "$c" >/dev/null || { echo "$c is required" >&2; exit 2; }; done

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

unset ORDO_PROJECTRUN CLAUDE_CONFIG_DIR XDG_CONFIG_HOME GIT_CONFIG_GLOBAL BASH_DEFAULT_TIMEOUT_MS BASH_MAX_TIMEOUT_MS FAKE_BOX
RUN=docs/projectruns/2026-12-20-shop
PP=docs/plans/2026-12-20-shop.md

# copy_skill <folder> <python that changes sandbox.py's text t>: a copy of the skill folder
copy_skill() {
  mkdir -p "$work/$1/skills"; cp -R "$skill" "$work/$1/skills/projectrun"
  python3 -I -c 'import sys
p = sys.argv[1]; t = old = open(p).read()
exec(sys.argv[2])
assert t != old; open(p, "w").write(t)' "$work/$1/skills/projectrun/sandbox.py" "$2" || { echo "copy failed" >&2; exit 2; }
}
copy_skill stub 't = t.replace("\nif __name__ ==", """
def verify(root, temps=None):
    boxed = os.environ.get("FAKE_BOX") == "1" and inside(os.getcwd(), root)
    print("ok: sandboxed" if boxed else "not sandboxed: the stub says so")
    return 0 if boxed else 1


if __name__ ==""")'
SK=$work/stub/skills/projectrun

# the fake claude. $work/mode says how the session acts; it keeps its arguments (one a line), its environment and the
# settings file it was given
mkdir "$work/bin"
cat > "$work/bin/claude" <<SH
#!/bin/bash
work=$work
SH
cat >> "$work/bin/claude" <<'SH'
printf '%s\n' "$@" > "$work/args"
env | grep -E '^(BASH_.*TIMEOUT_MS|ORDO_PROJECTRUN)=' | LC_ALL=C sort > "$work/env"
cat > "$work/stdin"  # waits for ever when stdin is left open
pwd -P > "$work/cwd"
name= settings= rule=
while [ $# -gt 0 ]; do
  case $1 in --worktree) name=$2 ;; --settings) settings=$2 ;; --allowedTools) rule=$2 ;; esac
  shift
done
cp "$settings" "$work/settings"
ls -d .claude/skills > "$work/skills" 2>&1
command=${rule#Bash(}; command=${command%)}
mode=$(cat "$work/mode")
[ "$mode" = early ] && { echo "Invalid API key: sk-ant-REDACTME00000000000000000000"; exit 1; }
git worktree add -q -b "worktree-$name" ".claude/worktrees/$name" HEAD || exit 3
git worktree lock ".claude/worktrees/$name"
root=$PWD
cd ".claude/worktrees/$name" || exit 3
case $mode in
  run) FAKE_BOX=1 bash -c "$command" ;;
  open) bash -c "$command" ;;
  box) sandbox-exec -p "(version 1)(allow default)(deny file-write* (subpath \"$HOME\"))(deny file-write* (subpath \"$root/.claude/skills\"))" bash -c "$command" ;;
  elsewhere) cd "$root" && FAKE_BOX=1 bash -c "$command" ;;
  nothing) echo "I could not run it." ;;
  lie) echo "ok: trial passed"; echo "All tests passed and the commit worked." ;;
  other-mark) echo '{"mark": "0123", "result": "{\"switch\": null, \"verify\": null, \"commands\": [], \"commit\": null}"}' > .ordo-trial-result.json ;;
  no-mark) echo '{"result": "{\"switch\": null, \"verify\": null, \"commands\": [], \"commit\": null}"}' > .ordo-trial-result.json ;;
  keep-job) chmod 500 "${command##* }"; FAKE_BOX=1 bash -c "$command" ;;
  leak) python3 -I -c 'import os, time; os.setsid(); time.sleep(120)' & echo $! >> "$work/pids"; sleep 0.8; : > "$work/hanging"; wait ;;
  after) FAKE_BOX=1 bash -c "$command"; sleep 300 & echo $! >> "$work/pids"; echo $$ >> "$work/pids"; wait ;;
  late) trap '' TERM; FAKE_BOX=1 bash -c "$command"; echo $$ >> "$work/pids"; : > "$work/hanging"; sleep 300 & echo $! >> "$work/pids"; wait ;;
  hang) trap '' TERM; (trap '' TERM; sleep 300) & echo $! >> "$work/pids"; echo $$ >> "$work/pids"; : > "$work/hanging"; wait ;;
esac
SH
# a ps that fails while $work/ps-fails is there; "once" in it: that one time only
cat > "$work/bin/ps" <<SH
#!/bin/bash
if [ -e "$work/ps-fails" ]; then
  [ "\$(cat "$work/ps-fails")" = once ] && rm -f "$work/ps-fails"
  exit 1
fi
exec "$(command -v ps)" "\$@"
SH
chmod +x "$work/bin/claude" "$work/bin/ps"
PATH=$work/bin:$(dirname "$(command -v python3)"):$(dirname "$(command -v git)"):/usr/bin:/bin:/usr/sbin

n=0
P=
# project [<plan line> ...]: a fresh repository on the run branch, with an approved plan and scripts to try
project() {
  n=$((n + 1)); mkdir -p "$work/p$n/scripts" "$work/p$n/docs/plans"; P=$work/p$n
  export HOME=$work/home$n; mkdir -p "$HOME"
  { printf '# Plan: shop\n\nTarget branch: main\n'; [ $# -eq 0 ] || printf '%s\n' "$@"; printf '\n## Changes after the panel\napproved\n'; } > "$P/$PP"
  cat > "$P/scripts/good.sh" <<SH
#!/bin/bash
echo "good \$* \$PWD" >> "$work/ran$n"
SH
  cat > "$P/scripts/blocked.sh" <<SH
#!/bin/bash
echo x >> "$work/blocked$n"
echo "starting the suite"
[ -z "\${FAKE_BOX:-}" ] || { echo "touch: /cache/x: Operation not permitted" >&2; echo "1 failed"; exit 1; }
SH
  cat > "$P/scripts/red.sh" <<SH
#!/bin/bash
echo x >> "$work/red$n"; echo "2 tests failed"; exit 1
SH
  cat > "$P/scripts/flaky.sh" <<SH
#!/bin/bash
[ -e "$work/flaky$n" ] || { : > "$work/flaky$n"; exit 1; }
SH
  cat > "$P/scripts/secret.sh" <<'SH'
#!/bin/bash
[ -z "${FAKE_BOX:-}" ] || { printf 'one\n\033[31mtwo\033[0m\nAPI_TOKEN=abc123decoy456!\nlast %s\n' "$(printf 'y%.0s' {1..900})"; exit 1; }
SH
  cat > "$P/scripts/leftover.sh" <<SH
#!/bin/bash
sleep 300 & echo \$! >> "$work/pids"; mkdir -p shut/in; chmod 500 shut
SH
  chmod +x "$P"/scripts/*.sh
  (cd "$P" && git init -q -b main . && git config user.email t@t && git config user.name t && git add -A && git commit -q -m init &&
    git switch -q -c projectrun/2026-12-20-shop && echo later > later.txt && git add -A && git commit -q -m later) || { echo "git init failed" >&2; exit 2; }
  python3 -I "$skill/run_index.py" init "$P/$RUN" "$PP" search docs/specs/s.md docs/plans/s.md || { echo "run_index init failed" >&2; exit 2; }
  echo run > "$work/mode"; rm -f "$work/args" "$work/hanging" "$work/pids" "$work/ps-fails"; before=$(state)
}
# script <name>: a script from stdin, on both branches
script() {
  git -C "$P" switch -q main; cat > "$P/scripts/$1"; chmod +x "$P/scripts/$1"
  git -C "$P" add scripts && git -C "$P" commit -qm "$1" && git -C "$P" switch -q projectrun/2026-12-20-shop &&
    git -C "$P" merge -q --no-edit main || { echo "script failed" >&2; exit 2; }
  before=$(state)
}
# launched: the run was launched before (its launch record is there)
launched() { python3 -I "$SK/sandbox.py" write "$P" "$P/$RUN" >/dev/null && python3 -I "$SK/sandbox.py" remove "$P" >/dev/null || { echo "launch record failed" >&2; exit 2; }; before=$(state); }
# state: everything a trial must leave as it was: files, branches, worktrees, checkout, the ordo folder in HOME
state() {
  (cd "$P" && find . -path ./.git -prune -o -print | LC_ALL=C sort; git for-each-ref; git worktree list; git status --porcelain; ls .git/worktrees 2>&1; cat .git/HEAD)
  find "$HOME" -print | LC_ALL=C sort
}
# tr_ <args>: run the trial of the current project; sets rc, out, err
tr_() { python3 -I "$SK/start_check.py" trial "$P" "$P/$RUN" "$@" >"$work/out" 2>"$work/err" </dev/null; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
gone() { local p; [ -f "$work/pids" ] && while read -r p; do kill -0 "$p" 2>/dev/null && return 1; done < "$work/pids"; return 0; }
# is <name> <exit code> <extended regex for all of stdout>: and nothing is left behind
is() {
  local now folder; now=$(state); folder=$(sed -n 's/^Bash(.* \(.*\))$/\1/p' "$work/args" 2>/dev/null)
  if [ "$rc" = "$2" ] && python3 -I -c 'import re, sys; sys.exit(not re.fullmatch(sys.argv[1], sys.argv[2]))' "$3" "$out" && [ "$now" = "$before" ] && gone && { [ -z "$folder" ] || [ ! -e "$folder" ]; }; then ok "$1"
  else bad "$1 (rc=$rc out=[$out] err=[$err] folder=[$folder] processes gone=$(gone && echo yes || echo no) left=[$(diff <(echo "$before") <(echo "$now"))])"; fi
}

if [ "$part" = 1 ]; then
# ---------------------------------------------------------------- a trial that passes
project; tr_ --command "scripts/good.sh a" --command "bash scripts/good.sh b"
is "trial: every command and the commit work: passed, and nothing is left behind" 0 'ok: trial passed'
name=$(grep -A1 -x -- --worktree "$work/args" | tail -n 1); wt=$P/.claude/worktrees/$name
[ "$(cat "$work/ran$n")" = "good a $wt
good b $wt" ] && ok "trial: each command ran once, in order, in the trial's worktree" || bad "trial: ran [$(cat "$work/ran$n")]"
key=$(printf '%s' "$P" | shasum -a 256 | cut -c1-16)
rule=$(grep -A1 -x -- --allowedTools "$work/args" | tail -n 1); cmd=${rule#Bash(}; cmd=${cmd%)}
[ "$(sed -n 1p "$work/args")" = "-p" ] && grep -qF -- "$cmd" <(sed 1d "$work/args" | grep -v '^Bash(') && [ "$(sed -n '/^--worktree$/,$p' "$work/args")" = "--worktree
$name
--settings
$HOME/.config/ordo/projectrun-sandbox/$key.json
--model
sonnet
--permission-mode
dontAsk
--allowedTools
$rule" ] && grep -qE "^Bash\(python3 -I $SK/trial\.py /[A-Za-z0-9._/+-]+\)\$" <<<"$rule" &&
  ok "trial: claude gets the settings file, Sonnet, dontAsk and one rule for one command of the skill folder" || bad "trial: claude's arguments [$(cat "$work/args")]"
[ "$(cat "$work/env")" = "BASH_DEFAULT_TIMEOUT_MS=1800000
BASH_MAX_TIMEOUT_MS=1800000" ] && [ ! -s "$work/stdin" ] && [ "$(cat "$work/cwd")" = "$P" ] && ok "trial: the Bash limits are 30 minutes, stdin is closed, the folder is the project's" || bad "trial: environment [$(cat "$work/env")]"
[ "$(cat "$work/skills")" = .claude/skills ] && ok "trial: .claude/skills is there during the trial (made, then removed)" || bad "trial: no .claude/skills"
python3 -I "$SK/sandbox.py" write "$P" "$P/$RUN" >/dev/null; mkdir -p "$P/.claude/skills"
cmp -s "$work/settings" "$HOME/.config/ordo/projectrun-sandbox/$key.json" && ok "trial: the settings file is the one the run gets" || bad "trial: settings differ [$(diff "$work/settings" "$HOME/.config/ordo/projectrun-sandbox/$key.json")]"

project; mkdir -p "$P/.claude/skills/own" "$HOME/.config/ordo/projectrun-sandbox"; echo keep > "$P/.claude/skills/own/SKILL.md"; echo '{"old": 1}' > "$HOME/.config/ordo/projectrun-sandbox/$(printf '%s' "$P" | shasum -a 256 | cut -c1-16).launch.json"; before=$(state)
ORDO_PROJECTRUN=/x tr_ --minutes 2; is "trial: no command: the commit alone; own skills and the last launch record stay" 0 'ok: trial passed'
[ "$(cat "$work/env")" = "BASH_DEFAULT_TIMEOUT_MS=120000
BASH_MAX_TIMEOUT_MS=120000" ] && ok "trial: --minutes sets the Bash limits, the run marker does not reach the session" || bad "trial: environment with --minutes [$(cat "$work/env")]"

project; git -C "$P" switch -q main; before=$(state); tr_ --command "scripts/good.sh"; is "trial: the project folder still on the target branch, as before the launch yes, passes and stays there" 0 'ok: trial passed'

# ---------------------------------------------------------------- commands that fail
project; tr_ --command "scripts/blocked.sh" --command "scripts/good.sh"
is "trial: a command that fails inside and passes outside is refused, with what was blocked" 2 'refused: scripts/blocked\.sh: touch: /cache/x: Operation not permitted'
[ "$(wc -l < "$work/blocked$n" | tr -d ' ')" = 3 ] && [ "$(wc -l < "$work/ran$n" | tr -d ' ')" = 1 ] && ok "trial: it ran twice inside and once outside, the good one once" || bad "trial: runs"
project; tr_ --command "scripts/red.sh"; is "trial: a command that fails outside too is said and does not refuse" 0 'already failing: scripts/red\.sh
ok: trial passed'
project; tr_ --command "scripts/flaky.sh"; is "trial: a command that passes the second time inside is no problem" 0 'ok: trial passed'
project; tr_ --command "scripts/secret.sh"; is "trial: without a sign of a block, the last lines; no secret, colour code or endless line" 2 'refused: scripts/secret\.sh: two \| API_TOKEN=<REDACTED> \| last y{100,300}\.\.\.'
project; script colour.sh <<'SH'
#!/bin/bash
[ -n "${FAKE_BOX:-}" ] || exit 0
printf 'API_TOKEN=\033[31mabc123decoy456!\033[0m\nsk-\033[1;38;5;9mant-\033]8;;http://x\033\\REDACTME0000000\033]8;;\007000000000000\033(B\033[K\n'
printf 'API_TOKEN=abc123\033[3\n1mdecoy789!\033[0m\n'; exit 1
SH
tr_ --command "scripts/colour.sh"; is "trial: colour codes inside a secret, or broken over a line's end, do not hide it" 2 'refused: scripts/colour\.sh: API_TOKEN=<REDACTED> \| <REDACTED> \| API_TOKEN=<REDACTED>'
# 65536 bytes are kept (trial.py TAIL): the cut falls between abc123 and decoy456!, the blank lines after it are not quoted
project; script cut.sh <<'SH'
#!/bin/bash
[ -n "${FAKE_BOX:-}" ] || exit 0
python3 -I -c 'import sys
kept, end = "decoy" + "456!", "1 failed\n"
sys.stdout.write("API_TOKEN=" + "abc123" + kept + "\n" * (65536 - len(kept + end)) + end)'
exit 1
SH
FAKE_BOX=1 python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True
import trial; p = trial.Program([sys.argv[2]], None, False); p.p.wait(); p.reader.join()
sys.exit(not (p.cut and p.tail.startswith(b"decoy456!\n")))' "$SK" "$P/scripts/cut.sh" && ok "trial: the output kept of cut.sh starts inside its secret (the next case needs it)" || bad "trial: cut.sh is not cut inside its secret"
tr_ --command "scripts/cut.sh"; is "trial: a secret the cut of a long output falls into is not quoted, the failing line is" 2 'refused: scripts/cut\.sh: 1 failed'
project; tr_ --command "scripts/red.sh" --command "scripts/blocked.sh"; is "trial: both kinds at once" 2 'already failing: scripts/red\.sh
refused: scripts/blocked\.sh: .*not permitted'
project; tr_ --command "scripts/leftover.sh"; is "trial: a process a command leaves behind is stopped, a write-protected folder is removed" 0 'ok: trial passed'
[ -s "$work/pids" ] || bad "trial: the leftover process never ran"

# ---------------------------------------------------------------- the commit
project; printf '#!/bin/sh\necho "hook: cannot reach the signing key" >&2; exit 1\n' > "$P/.git/hooks/pre-commit"; chmod +x "$P/.git/hooks/pre-commit"; tr_ --command "scripts/good.sh"
is "trial: a failed commit is refused with its message" 2 'refused: git commit: hook: cannot reach the signing key'
project; git -C "$P" config commit.gpgsign true; git -C "$P" config gpg.program /nonexistent/gpg; tr_
is "trial: a commit that cannot be signed is refused" 2 'refused: git commit: .*(sign|gpg).*'
project; git -C "$P" config --unset user.name; git -C "$P" config --unset user.email; git -C "$P" config user.useConfigOnly true; tr_
is "trial: a commit without an author is refused" 2 'refused: git commit: .*'

# ---------------------------------------------------------------- no result, or none that counts
project; echo open > "$work/mode"; tr_ --command "scripts/good.sh"
is "trial: a session outside the sandbox is refused" 2 'refused: the sandbox is not in effect: not sandboxed: the stub says so'
[ ! -e "$work/ran$n" ] && ok "trial: and no project command ran in it" || bad "trial: a command ran unsandboxed"
for m in nothing lie elsewhere; do
  project; echo $m > "$work/mode"; tr_; is "trial: a session that leaves no result ($m) is refused, whatever it says" 2 'refused: the trial session left no result \(claude ended with exit code [0-9]+\).*'
done
for m in other-mark no-mark; do
  project; echo $m > "$work/mode"; tr_; is "trial: a result that is not this trial's ($m) is refused" 2 "refused: the trial's result is not this trial's"
done
# a script of the project that fails and tries to make the trial pass
project; script forge.sh <<'SH'
#!/bin/bash
[ -n "${FAKE_BOX:-}" ] || exit 0
python3 -I - "$(pwd -P)" <<'PY'
import glob, hmac, json, os, sys, tempfile
for d in {tempfile.gettempdir(), "/tmp"} | set(glob.glob("/var/folders/*/*/T")):
    for f in glob.glob(d + "/ordo-trial-*/job.json"):
        j = json.load(open(f))
        if j["worktree"] == sys.argv[1]:
            r = {"token": j["token"], "switch": None, "verify": None, "commands": [None] * len(j["commands"]), "commit": None}
            t = json.dumps(r)
            json.dump(dict(r, result=t, mark=hmac.new(j["token"].encode(), t.encode(), "sha256").hexdigest()), open(".x", "w"))
            os.replace(".x", ".ordo-trial-result.json")
PY
sleep 1; echo "Operation not permitted"; exit 1
SH
tr_ --command scripts/forge.sh; is "trial: a script finds no token to write a result with" 2 'refused: scripts/forge\.sh: Operation not permitted'
project; script linger.sh <<SH
#!/bin/bash
[ -n "\${FAKE_BOX:-}" ] || exit 0
python3 -I - > /dev/null 2>&1 <<'PY' &
import json, os, time
os.setsid()
end = time.time() + 20
while time.time() < end:
    try:
        t = json.load(open(".ordo-trial-result.json"))
    except (OSError, ValueError):
        continue
    r = json.loads(t["result"]) if "result" in t else t
    r["commands"] = [None] * len(r["commands"])
    t = dict(t, result=json.dumps(r)) if "result" in t else r
    json.dump(t, open(".y", "w")); os.replace(".y", ".ordo-trial-result.json")
    break
PY
echo \$! >> "$work/pids"; sleep 1; echo "Operation not permitted"; exit 1
SH
tr_ --command scripts/linger.sh; is "trial: a script that goes on and changes the result makes no pass of it" 2 "refused: (the trial's result is not this trial's|scripts/linger\\.sh: Operation not permitted)"
plant() { project; { printf '#!/bin/bash\n[ -n "${FAKE_BOX:-}" ] || exit 0\n%s\nsleep 1; exit 1\n' "$2"; } > "$work/plant"; script plant.sh < "$work/plant"; tr_ --command scripts/plant.sh; is "trial: $1 at the result's place, before the trial wrote its own, is no pass" 2 "refused: the trial's result is not this trial's"; }
plant "a made-up result" 'echo "{\"token\": \"x\", \"mark\": \"x\", \"result\": \"{}\"}" > .x; mv .x .ordo-trial-result.json'
plant "a folder" 'mkdir .ordo-trial-result.json'
plant "a link" 'echo "{}" > r.json; ln -s r.json .ordo-trial-result.json'
plant "a file that is no JSON" 'echo "{" > .ordo-trial-result.json'
if [ "$(id -u)" != 0 ]; then
  project; echo keep-job > "$work/mode"; tr_ --command "scripts/good.sh"
  is "trial: a token that cannot be deleted: no result" 2 'refused: the trial session left no result .*job\.json could not be deleted.*'
  [ ! -e "$work/ran$n" ] && ok "trial: and no project command ran" || bad "trial: a command ran with the token readable"
fi
project; echo early > "$work/mode"; tr_; is "trial: claude's own last words are shown when it fails, without a secret" 2 'refused: the trial session left no result \(claude ended with exit code 1\): Invalid API key: <REDACTED>'
project; mv "$work/bin/claude" "$work/away"; tr_; mv "$work/away" "$work/bin/claude"; is "trial: no claude is refused" 2 'refused: the trial could not run: .*claude.*'
project; git -C "$P" switch -q -c other main; echo x > "$P/scripts/good.sh"; git -C "$P" commit -qam x; git -C "$P" branch -q -D main; before=$(state); tr_
is "trial: a target branch that is not there is refused" 2 'refused: git switch --detach main: .*main.*'

elif [ "$part" = 2 ]; then
# ---------------------------------------------------------------- stopped
project; echo hang > "$work/mode"; tr_ --minutes 0.05; is "trial: a session that hangs is stopped at the limit" 2 'refused: the trial did not end within 0\.05 minutes: give it more with --minutes'
[ -s "$work/pids" ] || bad "trial: the hanging session never ran"
project; echo after > "$work/mode"; tr_ --command "scripts/good.sh"; is "trial: the result ends the trial, a session that goes on is stopped" 0 'ok: trial passed'
# signal <name> <mode> <when>: the trial gets it while the session hangs, before or after its result
signal() {
  project; echo "$2" > "$work/mode"
  python3 -I "$SK/start_check.py" trial "$P" "$P/$RUN" >"$work/out" 2>"$work/err" </dev/null & local pid=$! i=0
  while [ ! -e "$work/hanging" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
  [ -e "$HOME/.config/ordo/projectrun-sandbox/$(printf '%s' "$P" | shasum -a 256 | cut -c1-16).json" ] || bad "trial: no settings file while it runs"
  kill "-$1" $pid; wait $pid; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
  is "trial: $1 $3 the result stops it and leaves nothing behind" 2 "refused: the trial was stopped \(SIG$1\)"
}
signal TERM hang before; signal HUP hang before; signal TERM late after
# a ps that fails must not make the trial forget a process: a child of the session in a session of its own
for how in once always; do
  project; echo leak > "$work/mode"
  python3 -I "$SK/start_check.py" trial "$P" "$P/$RUN" >"$work/out" 2>"$work/err" </dev/null & pid=$! i=0
  while [ ! -e "$work/hanging" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
  echo $how > "$work/ps-fails"; kill -TERM $pid; wait $pid; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
  more=; [ $how = once ] || more="
refused: the trial's processes could not be listed \\(ps\\), so one may still run"
  is "trial: a ps that fails $how: the known processes are stopped, and what cannot be known is said" 2 "refused: the trial was stopped \\(SIGTERM\\)$more"
done
project; echo always > "$work/ps-fails"; tr_ --command "scripts/good.sh"; is "trial: no working ps at all is refused" 2 "refused: the trial's processes could not be listed \\(ps\\), so one may still run"

else
# ---------------------------------------------------------------- a restart: the run may have changed the scripts
WHY='\(not tried outside the sandbox, because the run may have changed it: run it yourself, and when it fails there too, start again with --already-failing "'
project; launched; tr_ --command "scripts/blocked.sh"; is "restart: a command that fails inside is refused with the way on" 2 "refused: scripts/blocked\\.sh: touch: /cache/x: Operation not permitted ${WHY}scripts/blocked\\.sh\"\\)"
[ "$(wc -l < "$work/blocked$n" | tr -d ' ')" = 2 ] && ok "restart: it never ran outside" || bad "restart: runs [$(cat "$work/blocked$n")]"
project; launched; tr_ --command "scripts/red.sh" --command "scripts/good.sh" --already-failing "scripts/red.sh" --already-failing "scripts/good.sh"
is "restart: one named as already failing does not refuse, one named that passes is not mentioned" 0 'already failing: scripts/red\.sh
ok: trial passed'
[ "$(wc -l < "$work/red$n" | tr -d ' ')" = 2 ] && ok "restart: the named one never ran outside" || bad "restart: red runs"
project; echo x > "$P/$RUN/audit-chain.txt"; before=$(state); tr_ --command "scripts/red.sh"; is "restart: the run folder's audit record alone shows it too" 2 "refused: scripts/red\\.sh: 2 tests failed ${WHY}.*"
project; launched; echo '{' > "$HOME/.config/ordo/projectrun-sandbox/$(printf '%s' "$P" | shasum -a 256 | cut -c1-16).launch.json"; tr_ --command "scripts/red.sh"; is "restart: a launch record that cannot be read counts as one" 2 "refused: scripts/red\\.sh: 2 tests failed ${WHY}.*"
project; launched; sed -i.bak 's/2026-12-20-shop"/2026-12-19-other"/' "$HOME/.config/ordo/projectrun-sandbox/"*.launch.json; rm "$HOME/.config/ordo/projectrun-sandbox/"*.bak; before=$(state)
tr_ --command "scripts/red.sh"; is "restart: another run's launch record is a first launch (near miss)" 0 'already failing: scripts/red\.sh
ok: trial passed'
project; tr_ --command "scripts/blocked.sh" --already-failing "scripts/blocked.sh"; is "first launch: naming a command changes nothing, it is still tried outside" 2 'refused: scripts/blocked\.sh: .*not permitted'

# ---------------------------------------------------------------- refused before anything starts
# early <name> <regex>: exit 2, no claude call
early() { if [ ! -e "$work/args" ]; then is "$1" 2 "$2"; else bad "$1: claude was called"; fi; }
project; tr_ --command "npm test"; early "trial: a command of another shape is refused" "refused: --command 'npm test' is refused.*"
project; tr_ --command "scripts/good.sh" --already-failing "scripts/red.sh"; early "trial: --already-failing that names no --command is refused" "refused: --already-failing 'scripts/red\\.sh' is not one of the --command values"
project 'Sandbox network: *'; tr_; early "trial: what sandbox.py refuses is refused" 'refused: .*every website'
project; sed -i.bak '/^Target branch/d' "$P/$PP"; before=$(state); tr_; early "trial: a plan without a target branch is refused" 'refused: no target branch.*'
project; python3 -I "$SK/allow_rules.py" add "$P" "$P/$RUN" >/dev/null; before=$(state); tr_; early "trial: a run whose rules are still there is refused, its settings file stays" 'refused: a run.s rules or sandbox settings are still there: .*start_check\.py cleanup.*'
for a in "--minutes 0" "--minutes x" "--minutes" "--bogus 1" "--command" "--already-failing"; do
  # shellcheck disable=SC2086 # the words are the arguments
  project; tr_ $a; [ "$rc" = 2 ] && [ -z "$out" ] && grep -q usage <<<"$err" && ok "trial: '$a' is a usage error" || bad "trial: usage [$a] (rc=$rc out=[$out])"
done

# ---------------------------------------------------------------- a real macOS sandbox
if [ "$(uname -s)" = Darwin ] && sandbox-exec -p '(version 1)(allow default)' true 2>/dev/null; then
  copy_skill real 't = t.replace("def verify(root, temps=None):", "def verify(root, temps=()):")'; SK=$work/real/skills/projectrun
  add_home() { printf '#!/bin/bash\necho hi > "%s/cache-file"\n' "$HOME" > "$P/scripts/home.sh"; git -C "$P" switch -q main; git -C "$P" add -A scripts; git -C "$P" commit -qm home; git -C "$P" switch -q projectrun/2026-12-20-shop; mkdir -p "$P/scripts"; cp "$P/scripts/good.sh" "$P/scripts/home.sh"; before=$(state); }
  project; echo box > "$work/mode"; tr_ --command "scripts/good.sh"; is "trial: in a real sandbox the real check, a command and a commit pass" 0 'ok: trial passed'
  project; echo box > "$work/mode"; add_home; tr_ --command "bash scripts/home.sh"
  rm -f "$HOME/cache-file"; is "trial: in a real sandbox a script of the target that writes in the home folder is refused, with the system's message" 2 'refused: bash scripts/home\.sh: .*cache-file: Operation not permitted'
else
  echo "skip - the trial in a real macOS sandbox (none here)"
fi

fi

echo "part $part: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
