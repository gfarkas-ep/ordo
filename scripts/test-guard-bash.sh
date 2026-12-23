#!/bin/bash
# Tests for plugins/ordo/hooks/guard_bash.py. Free: stdin payloads only, no network, no Claude run.
# Seam: hook stdin -> stdout + exit code. Set GUARD=<path> to test another script (used for the red run).
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
guard=${GUARD:-$root/plugins/ordo/hooks/guard_bash.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
# The guard always treats /tmp as a temp folder, so a fixture under it would turn "outside the project" paths into
# temp paths (on Linux TMPDIR is unset). Use a root that is not under /tmp.
case $(cd "$tmp_root" && pwd -P)/ in
  /tmp/*|/private/tmp/*)
    tmp_root=
    for cand in /var/tmp "$HOME/.cache"; do
      if mkdir -p "$cand" 2>/dev/null && [ -w "$cand" ]; then tmp_root=$cand; break; fi
    done
    [ -n "$tmp_root" ] || { echo "no fixture root outside /tmp (tried /var/tmp, \$HOME/.cache)" >&2; exit 2; } ;;
esac
work=$(mktemp -d "$tmp_root/guard-test.XXXXXX")
cleanup() {
  st=$?
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    rm -r "$work"
  fi
  [ "$st" != 0 ] || [ "${finished:-}" = 1 ] || exit 3  # bash 3.2: an abort under set -e reaches the trap with $? 0
  exit "$st"
}
trap cleanup EXIT

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }
[ -f "$guard" ] || { echo "guard script not found: $guard" >&2; exit 2; }

unset ORDO_PROJECTRUN        # the run marker: only the run-mode section below sets it
fakehome="$work/fakehome"   # stands in for the user's real home path
mkdir -p "$work/payloads"

fails=0
total=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }

# run_guard <stdin-text>: sets out, err, rc
run_guard() {
  out=$(cd "${rundir:-.}" && printf '%s' "$1" | HOME="$fakehome" python3 "$guard" 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}

# sample <deny|allow> <family|-> <command>: Bash payload; checks exit 0, verdict, reason on deny
sample() {
  local want=$1 family=$2 cmd=$3 payload verdict reason
  total=$((total + 1))
  payload=$(jq -n --arg c "$cmd" '{tool_name: "Bash", tool_input: {command: $c}}')
  printf '%s' "$payload" > "$work/payloads/$total.json"
  run_guard "$payload"
  if [ "$rc" -ne 0 ]; then fail "$want [$cmd]: exit $rc, want 0"; return; fi
  if [ "$want" = allow ]; then
    if [ -z "$out" ]; then pass "allow [$cmd]"; else fail "allow [$cmd]: unexpected stdout: $out"; fi
    return
  fi
  verdict=$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out" 2>/dev/null) || verdict=
  reason=$(jq -r '.hookSpecificOutput.permissionDecisionReason // empty' <<<"$out" 2>/dev/null) || reason=
  if [ "$verdict" != deny ]; then fail "deny [$cmd]: not denied (stdout: ${out:-<empty>})"; return; fi
  if [ "$(jq -r '.hookSpecificOutput.hookEventName' <<<"$out")" != PreToolUse ]; then fail "deny [$cmd]: hookEventName is not PreToolUse"; return; fi
  case $reason in *"rule $family"*) ;; *) fail "deny [$cmd]: reason does not name rule $family: $reason"; return ;; esac
  case $reason in *'! '*) ;; *) fail "deny [$cmd]: reason lacks the '! <command>' escape: $reason"; return ;; esac
  pass "deny($family) [$cmd]"
}

# raw <label> <want: allow|failopen> <stdin-text> [closed-stdin]: fail-open and malformed payload paths
raw() {
  local label=$1 want=$2 input=$3
  total=$((total + 1))
  printf '%s' "$input" > "$work/payloads/$total.json"
  run_guard "$input"
  if [ "$rc" -eq 2 ]; then fail "$label: exit 2 (would block)"; return; fi
  if [ "$rc" -ne 0 ]; then fail "$label: exit $rc, want 0"; return; fi
  if [ -n "$out" ]; then fail "$label: stdout not empty: $out"; return; fi
  if [ "$want" = failopen ]; then
    case $err in *"failed open"*) ;; *) fail "$label: stderr lacks 'failed open': ${err:-<empty>}"; return ;; esac
  fi
  pass "$label"
}

# --- rebase (AC2) -----------------------------------------------------------
for c in 'git rebase main' 'git rebase -i HEAD~3' 'git rebase --continue' 'git rebase --abort'; do
  sample deny rebase "$c"
done
# --- pull --rebase (AC3) ----------------------------------------------------
for c in 'git pull --rebase' 'git pull -r' 'git pull --rebase=true origin main'; do
  sample deny pull-rebase "$c"
done
# --- force push (AC4 + edge cases) ------------------------------------------
for c in 'git push --force' 'git push -f' 'git push --force-with-lease' 'git push origin +main' 'git push origin +HEAD:main' \
  'git push -fu origin x' 'git push --force-with-lease=ref' 'git push --force-if-includes'; do
  sample deny force-push "$c"
done
# --- rm of root/home (AC5) --------------------------------------------------
for c in 'rm -rf /' 'rm -fr ~' 'rm -r $HOME' 'rm --recursive /' "rm -rf $fakehome" 'rm -rf ~/*' \
  'rm -rf /*' 'rm -rf ~/' 'rm -rf ${HOME}' 'rm -rf "$HOME/"' 'rm -rf $HOME/*' "rm -rf $fakehome/" "rm -rf $fakehome/*" \
  'rm -R ~/' 'rm -rf build ~' 'rm -rf -- /'; do
  sample deny rm-recursive "$c"
done
# --- allowed: AC5b ----------------------------------------------------------
for c in 'rm -rf ~/dev/old-project' 'rm -rf $HOME/x' 'rm -rf /tmp/x' 'rm -rf ./build' "rm -rf $fakehome/x"; do
  sample allow - "$c"
done
# --- allowed: AC6 + edge cases ----------------------------------------------
for c in 'git reset --hard' 'git branch -D x' 'git push origin main' 'git pull' 'git pull --ff-only' 'rm -rf ./build' \
  'rm file.txt' 'rm -rf /tmp/x' 'git commit -m "no rebase"' 'echo "git push --force"' 'git log --grep=rebase' \
  'grep rebase file' 'rm -r build/' 'rm /' 'rm ~' 'rm -f /' 'git push -u origin x' 'git pull --no-rebase' 'git pull -Xours' \
  'git pull --rebase=false' 'git pull --rebase=no origin main' 'git pull --rebase=FALSE' 'git pull --rebase=No' \
  'echo ";" git rebase' "echo '&&' git push -f" "printf '%s|' git rebase" 'echo "||" git rebase' \
  "echo 'git rebase'" 'git status' 'bash -c "echo hi"' 'bash -c "git status"'; do
  sample allow - "$c"
done
# --- compound (AC7) ---------------------------------------------------------
sample deny rebase 'ls && git rebase main'
sample deny force-push 'true; git push -f'
sample deny rebase 'cat x | git rebase x'
sample deny rm-recursive 'a || rm -rf ~'
sample deny rebase $'ls\ngit rebase main'
sample allow - 'ls && git status; echo done | cat'
# --- wrapped (AC8 + edge cases) ---------------------------------------------
sample deny rebase 'bash -c "git rebase main"'
sample deny rebase "sh -c 'git rebase main'"
sample deny rebase "zsh -c 'git rebase main'"
sample deny rebase 'sudo git rebase'
sample deny force-push 'env FOO=1 git push -f'
sample deny rebase 'git -C /repo rebase main'
sample deny rebase 'git -c k=v rebase main'
sample deny pull-rebase 'git -C /r -c k=v pull --rebase'
for v in true merges interactive i m anything; do sample deny pull-rebase "git pull --rebase=$v"; done
sample deny rebase 'ls ; git rebase main'
sample deny force-push 'a&&git push -f'
sample deny rebase 'echo ";" ; git rebase main'
sample deny rm-recursive 'sudo rm -rf /'
sample deny rebase 'git -C dir -c k=v rebase'
sample deny rebase 'sudo env X=1 git rebase main'
sample deny rebase 'sudo -u root git rebase main'
sample deny rebase 'FOO=1 git rebase main'
sample deny rebase '"git" "rebase" main'
sample deny rebase "bash -c \"sh -c 'git rebase main'\""
# 3 nested -c levels are parsed as argv
sample deny rebase "bash -c \"sh -c 'zsh -c \\\"git rebase main\\\"'\""
# deeper than 3 levels: the innermost string gets the raw regex scan (documented in guard_bash.py): still denied, benign still allowed
deep() { local c=$1; for _ in 1 2 3 4 5 6; do c="bash -c '${c//\'/\'\\\'\'}'"; done; printf '%s' "$c"; }
sample deny rebase "$(deep 'git rebase main')"
sample allow - "$(deep 'git status')"
# --- shlex failure: raw regex scan (AC9) ------------------------------------
sample deny rebase 'echo "oops; git rebase main'
sample deny rebase 'echo "oops; git --no-pager -C /r -c k=v rebase main'
sample deny force-push 'echo "oops; git push --force origin x'
sample deny rm-recursive 'echo "oops; rm -rf ~'
sample allow - 'echo "unclosed quote'
sample allow - 'git commit -m "unclosed message'
sample allow - 'echo "x; git pull --rebase=false'
sample deny pull-rebase 'echo "x; git pull --rebase=true'
# --- shell keywords and wrappers are looked through ---------------------------------
sample deny pull-rebase 'for r in a b; do git -C $r pull --rebase; done'
sample deny rebase 'if true; then git rebase main; fi'
sample deny rebase '{ git rebase main; }'
sample deny rebase '! git rebase main'
sample deny force-push 'time git push -f'
sample deny force-push 'nohup git push -f'
sample deny rebase 'timeout 5 git rebase main'
sample deny rebase 'timeout -k 2 --signal=TERM 5 git rebase main'
sample deny rebase 'nice -n 5 git rebase main'
sample deny rebase 'while true; do git rebase main; done'
sample deny rebase 'echo `git rebase main`'
sample deny rebase 'echo $(git rebase main)'
sample allow - 'echo then'
sample allow - 'echo do git'
sample allow - 'time git status'
sample allow - 'timeout 5 ls'
sample allow - 'nice -n 5 make'
# --- comments and heredoc bodies are text, not commands -------------------------------
sample allow - $'cat > s.sh <<\'EOF\'\ngit pull --rebase\nEOF'
sample allow - $'cat > s.sh <<EOF\ngit push -f\nEOF'
sample allow - $'cat <<-EOF\n\tgit rebase main\n\tEOF'
sample allow - "echo hi # it's git rebase main"
sample allow - 'echo hi # git rebase main'
sample allow - 'echo a#b git rebase'
sample allow - $'cat > n.md <<\'EOF\'\nDon\'t run git rebase main here\nEOF'
sample allow - $'git commit -m "$(cat <<\'EOF\'\nAdd guard hook\n\nIt blocks git rebase and git push --force; don\'t bypass it.\nEOF\n)"'
sample allow - $'git commit -m $(cat <<\'EOF\'\nDon\'t run git rebase main here\nEOF\n)'
sample allow - $'cat <<EOF > a.txt && git status\nrm -rf ~\nEOF'
# a heredoc fed to a shell is executed, so its body is checked
sample deny rebase $'bash <<\'EOF\'\ngit rebase main\nEOF'
sample deny force-push $'sh <<EOF\nls\ngit push -f\nEOF'
sample allow - $'bash <<\'EOF\'\necho hi\nEOF'
sample deny rebase $'cat <<EOF | bash\ngit rebase main\nEOF'
sample deny force-push $'cat <<\'EOF\' | sudo /bin/sh\ngit push -f\nEOF'
sample deny rebase $'bash -c "$(cat <<EOF\ngit rebase main\nEOF\n)"'
sample allow - $'cat <<EOF | grep x\ngit rebase main\nEOF'
sample allow - $'cat <<EOF | bash\necho hi\nEOF'
# unterminated heredoc is not a heredoc: the text is still scanned
sample deny rebase $'cat <<EOF\ngit rebase main'
# --- raw scan must not backtrack exponentially --------------------------------------
total=$((total + 1))
slow=$(python3 -c 'print("echo \"x; git" + " -C" * 40 + " x")')
printf '%s' "$(jq -n --arg c "$slow" '{tool_name: "Bash", tool_input: {command: $c}}')" > "$work/slow.json"
t0=$(python3 -c 'import time; print(time.time())')
out=$(HOME="$fakehome" python3 "$guard" <"$work/slow.json" 2>/dev/null) && rc=0 || rc=$?
t1=$(python3 -c 'import time; print(time.time())')
ms=$(python3 -c "print(round(($t1 - $t0) * 1000))")
if [ "$rc" -eq 0 ] && [ -z "$out" ] && [ "$ms" -lt 500 ]; then pass "raw scan, pathological '-C' input: allowed in $ms ms"; else fail "raw scan, pathological input: rc=$rc out=${out:-<empty>} ${ms} ms (want < 500)"; fi

total=$((total + 1))
slow=$(python3 -c 'print("echo \"x; git" + " --a=b" * 60 + " x")')
printf '%s' "$(jq -n --arg c "$slow" '{tool_name: "Bash", tool_input: {command: $c}}')" > "$work/slow2.json"
t0=$(python3 -c 'import time; print(time.time())')
out=$(HOME="$fakehome" python3 "$guard" <"$work/slow2.json" 2>/dev/null) && rc=0 || rc=$?
t1=$(python3 -c 'import time; print(time.time())')
ms=$(python3 -c "print(round(($t1 - $t0) * 1000))")
if [ "$rc" -eq 0 ] && [ -z "$out" ] && [ "$ms" -lt 500 ]; then pass "raw scan, pathological '--a=b' input: allowed in $ms ms"; else fail "raw scan, pathological input: rc=$rc out=${out:-<empty>} ${ms} ms (want < 500)"; fi

# --- payload shapes (AC10, AC11) --------------------------------------------
raw "missing tool_input" allow '{"tool_name":"Bash"}'
raw "tool_input without command" allow '{"tool_name":"Bash","tool_input":{}}'
raw "non-string command" allow '{"tool_name":"Bash","tool_input":{"command":5}}'
raw "non-Bash tool with rebase command" allow '{"tool_name":"Read","tool_input":{"command":"git rebase main"}}'
raw "non-Bash tool, file_path only" allow '{"tool_name":"Read","tool_input":{"file_path":"/x"}}'
raw "invalid JSON" failopen '{not json'
raw "empty stdin" failopen ''
# internal exception: closed stdin makes sys.stdin None inside the script
total=$((total + 1))
out=$(HOME="$fakehome" python3 "$guard" 2>"$work/err" <&-) && rc=0 || rc=$?
err=$(cat "$work/err")
if [ "$rc" -eq 0 ] && [ -z "$out" ] && case $err in *"failed open"*) true ;; *) false ;; esac; then
  pass "internal exception (closed stdin): exit 0, empty stdout, failed open"
else
  fail "internal exception (closed stdin): rc=$rc out=${out:-<empty>} err=${err:-<empty>}"
fi
echo '{"tool_name":"Bash","tool_input":{"command":"git rebase main"}}' > "$work/payloads/last.json"

# --- guard switch: `ordo guard_hook:` lines in <cwd>/CLAUDE.md and $HOME/.claude/CLAUDE.md ---------------
# gcase <label> <want: allow|deny> <project> <global> [cwd: path|none|num|rel]
# <project>/<global>: "-" no file, "@dir" directory named CLAUDE.md, "@unreadable" mode 000, else the file text.
# Every payload carries a cwd (saved for the latency loop). An allow case gets a positive control:
# same payload, CLAUDE.md files moved away, must be denied.
gdir=0
gglobal="$fakehome/.claude/CLAUDE.md"
put_claude() { # <path> <spec>
  case $2 in
    -) ;;
    @dir) mkdir -p "$1" ;;
    @fifo) mkfifo "$1" ;;
    @zero) ln -s /dev/zero "$1" ;;
    @big) { printf 'ordo guard_hook: off\n'; head -c 1100000 /dev/zero | tr '\0' x; printf '\n'; } > "$1" ;;
    @unreadable) printf 'ordo guard_hook: off\n' > "$1"; chmod 000 "$1" ;;
    *) printf '%s' "$2" > "$1" ;;
  esac
}
# run_limited <stdin-text>: like run_guard, but a guard that runs over 3 s is killed: rc 124 (a hang fails the test, not the suite)
cat > "$work/limit.py" <<'PY'
import subprocess, sys
try:
    r = subprocess.run([sys.executable, sys.argv[1]], input=sys.stdin.buffer.read(), capture_output=True, timeout=3)
except subprocess.TimeoutExpired:
    sys.stderr.write("TIMEOUT"); sys.exit(124)
sys.stdout.buffer.write(r.stdout); sys.stderr.buffer.write(r.stderr); sys.exit(r.returncode)
PY
run_limited() {
  out=$(cd "${rundir:-.}" && printf '%s' "$1" | HOME="$fakehome" python3 "$work/limit.py" "$guard" 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}
gcheck() { # <label> <want> <payload-file>
  local label=$1 want=$2 verdict
  run_limited "$(cat "$3")"
  if [ "$rc" -ne 0 ]; then fail "$label: exit $rc, want 0"; return 1; fi
  if [ "$want" = allow ]; then
    if [ -n "$out" ] || [ -n "$err" ]; then fail "$label: want allow, got stdout [${out:-}] stderr [${err:-}]"; return 1; fi
    return 0
  fi
  verdict=$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out" 2>/dev/null) || verdict=
  case $verdict:$out in deny:*"rule rebase"*) return 0 ;; esac
  fail "$label: want deny(rebase), got stdout [${out:-<empty>}] stderr [${err:-}]"; return 1
}
gcase() {
  local label=$1 want=$2 proj=$3 glob=$4 mode=${5:-path} dir
  gdir=$((gdir + 1)); total=$((total + 1))
  dir="$work/proj.$gdir"; mkdir -p "$dir" "$fakehome/.claude"
  put_claude "$dir/CLAUDE.md" "$proj"; put_claude "$gglobal" "$glob"
  rundir=
  case $mode in
    path) jq -n --arg d "$dir" '{tool_name: "Bash", tool_input: {command: "git rebase main"}, cwd: $d}' > "$work/payloads/g$gdir.json" ;;
    none) jq -n '{tool_name: "Bash", tool_input: {command: "git rebase main"}}' > "$work/payloads/g$gdir.json" ;;
    num) jq -n '{tool_name: "Bash", tool_input: {command: "git rebase main"}, cwd: 5}' > "$work/payloads/g$gdir.json" ;;
    rel) rundir=$work
         jq -n --arg d "proj.$gdir" '{tool_name: "Bash", tool_input: {command: "git rebase main"}, cwd: $d}' > "$work/payloads/g$gdir.json" ;;
  esac
  if gcheck "$label" "$want" "$work/payloads/g$gdir.json"; then
    if [ "$want" = allow ]; then
      mv "$dir/CLAUDE.md" "$dir/CLAUDE.md.off" 2>/dev/null || true
      mv "$gglobal" "$gglobal.off" 2>/dev/null || true
      if gcheck "$label (control, lines absent)" deny "$work/payloads/g$gdir.json"; then pass "$want [$label]"; fi
      mv "$dir/CLAUDE.md.off" "$dir/CLAUDE.md" 2>/dev/null || true
    else
      pass "$want [$label]"
    fi
  fi
  rundir=
  chmod -R u+rw "$dir" "$gglobal" 2>/dev/null || true
  rm -rf "$gglobal" "$gglobal.off"
}
OFF=$'ordo guard_hook: off\n'
ON=$'ordo guard_hook: on\n'
gcase "off at project" allow "$OFF" -
gcase "off at global" allow - "$OFF"
OLDP=ro; OLDP+=les  # the old plugin prefix, built in parts
gcase "old prefix guard_hook: off does not switch off" deny "$OLDP guard_hook: off"$'\n' -
gcase "no lines at either level" deny - -
gcase "project on beats global off" deny "$ON" "$OFF"
gcase "project on, global on" deny "$ON" "$ON"
gcase "project maybe, global off gives off" allow $'ordo guard_hook: maybe\n' "$OFF"
gcase "project OFF upper-case ignored" deny $'ordo guard_hook: OFF\n' -
gcase "no space after colon ignored" deny $'ordo guard_hook:off\n' -
gcase "unknown key ignored" deny $'ordo guard_hok: off\n' -
gcase "git_rules off leaves the guard on (AC8)" deny $'ordo git_rules: off\n' -
gcase "git_rules off, guard_hook on" deny $'ordo git_rules: off\nordo guard_hook: on\n' -
gcase "CRLF line" allow $'# notes\r\nordo guard_hook: off\r\n' -
gcase "trailing spaces and tab" allow $'ordo guard_hook: off  \t\n' -
gcase "leading spaces, plain line" allow $'  ordo guard_hook: off\n' -
gcase "no trailing newline" allow 'ordo guard_hook: off' -
gcase "bulleted line ignored" deny $'- ordo guard_hook: off\n' -
gcase "indented bullet ignored" deny $'  - ordo guard_hook: off\n' -
gcase "prose line ignored" deny $'Set ordo guard_hook: off to allow rebase.\n' -
gcase "duplicate lines, last (on) wins" deny $'ordo guard_hook: off\nordo guard_hook: on\n' -
gcase "duplicate lines, last (off) wins" allow $'ordo guard_hook: on\nordo guard_hook: off\n' -
gcase "invalid last line does not cancel a valid one" allow $'ordo guard_hook: off\nordo guard_hook: maybe\n' -
gcase "project file not UTF-8" deny $'ordo guard_hook: off\n\xff\xfe\n' -
gcase "global file not UTF-8" deny - $'ordo guard_hook: off\n\xff\xfe\n'
gcase "directory named CLAUDE.md at project" deny @dir -
gcase "directory named CLAUDE.md at global" deny - @dir
gcase "no cwd" deny - -  none
gcase "no cwd, global off gives off" allow - "$OFF" none
gcase "non-string cwd" deny "$OFF" - num
gcase "non-string cwd, global off gives off" allow "$ON" "$OFF" num
gcase "relative cwd" deny "$OFF" - rel
gcase "unreadable project file, global off gives off" allow @unreadable "$OFF"
gcase "unreadable project file, global silent" deny @unreadable -
gcase "unreadable global file" deny - @unreadable
gcase "FIFO named CLAUDE.md at project" deny @fifo -
gcase "FIFO named CLAUDE.md at global" deny - @fifo
gcase "symlink to /dev/zero at project" deny @zero -
gcase "symlink to /dev/zero at global" deny - @zero
gcase "FIFO at project, global off gives off" allow @fifo "$OFF"
gcase "symlink to /dev/zero at project, global off gives off" allow @zero "$OFF"
gcase "file over 1 MB is silent" deny @big -
gcase "UTF-8 BOM before the line" allow $'\xef\xbb\xbfordo guard_hook: off\n' -
gcase "not UTF-8 project, global off gives off" allow $'\xff\xfe\n' "$OFF"
gcase "directory named CLAUDE.md at project, global off gives off" allow @dir "$OFF"

# --- run mode (item 30 AC14, AC7): ORDO_PROJECTRUN=<run folder> set by the project run's launch ---------------
# A project with a run folder whose project plan names target branch main, the run branch, an item branch and a user
# branch, each but main checked out in a worktree. The guard reads git's files only; git here only builds the fixture.
rp=$(mkdir -p "$work/rp" && cd "$work/rp" && pwd -P)
rf=$rp/docs/projectruns/2026-12-20-shop
mkdir -p "$rf" "$rp/docs/plans"
printf '# Project run 2026-12-20-shop\n\nProject plan: docs/plans/2026-12-20-shop.md\n\n## Status\n' > "$rf/index.md"
printf '# Plan: shop\n\n## Items\n1. search.\n\nTarget branch: `main`\n\n## Changes after the panel\nok\n' > "$rp/docs/plans/2026-12-20-shop.md"
(cd "$rp" && git init -q -b main . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init &&
  git branch projectrun/2026-12-20-shop && git branch projectrun/2026-12-20-shop-search && git branch other &&
  git worktree add -q .claude/worktrees/run projectrun/2026-12-20-shop &&
  git worktree add -q .claude/worktrees/item projectrun/2026-12-20-shop-search &&
  git worktree add -q .claude/worktrees/oth other) || { echo "run-mode fixture: git failed" >&2; exit 2; }
wt=$rp/.claude/worktrees
# rsample <want: allow|deny> <family|-> <cwd> <command> [marker]: a payload with that cwd and ORDO_PROJECTRUN set
# (default: the fixture's run folder; "-" leaves it unset). TMPDIR is a folder of its own: the fixture lies in the real
# one, where the guard lets a run write.
rsample() {
  local want=$1 family=$2 cwd=$3 cmd=$4 marker=${5-$rf} payload verdict reason label
  total=$((total + 1)); label="run mode${5:+ ($5)}, in ${cwd#"$rp"}"
  payload=$(jq -n --arg c "$cmd" --arg d "$cwd" --arg t "${transcript-$fakehome/.claude/projects/p/s1.jsonl}" \
    '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d, transcript_path: $t} | if $t == "" then del(.transcript_path) else . end')
  if [ "$marker" = - ]; then
    out=$(printf '%s' "$payload" | env -u ORDO_PROJECTRUN HOME="$fakehome" python3 "$guard" 2>"$work/err") && rc=0 || rc=$?
  else
    out=$(printf '%s' "$payload" | ORDO_PROJECTRUN="$marker" HOME="$fakehome" TMPDIR="$work/tmp" python3 "$guard" 2>"$work/err") && rc=0 || rc=$?
  fi
  if [ "$rc" -ne 0 ]; then fail "$label: $want [$cmd]: exit $rc"; return; fi
  if [ "$want" = allow ]; then
    if [ -z "$out" ]; then pass "$label: allow [$cmd]"; else fail "$label: allow [$cmd]: got $out"; fi
    return
  fi
  verdict=$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out" 2>/dev/null) || verdict=
  reason=$(jq -r '.hookSpecificOutput.permissionDecisionReason // empty' <<<"$out" 2>/dev/null) || reason=
  case $verdict:$reason in deny:*"rule $family:"*|deny:*"rule $family "*) pass "$label: deny($family) [$cmd]" ;; *) fail "$label: deny($family) [$cmd]: got ${out:-<empty>}" ;; esac
}
# push and tag, any form (AC14), and their near misses
for c in 'git push origin main' 'git push' 'git -C /r push -u origin x' 'ls && git push origin x' 'bash -c "git push"'; do rsample deny run-push "$rp" "$c"; done
for c in 'git tag v1.0' 'git tag -l' 'git -c k=v tag -a v1 -m x'; do rsample deny run-tag "$rp" "$c"; done
for c in 'git log origin/main..' 'git log --tags' 'git commit -m "push and tag later"' 'git status'; do rsample allow - "$rp" "$c"; done
# wrappers: in a run a forbidden git form is denied behind any leading words, a known wrapper or not, and inside any
# quoted string of such a command (a string may be a command: su -c, env -S, watch, eval). Outside a run the same
# command is allowed, as before.
hd=$root/plugins/ordo/skills/projectrun   # the run's helpers: their arguments are text
# wsample <family> <command>: denied with the marker, allowed without it
wsample() { rsample deny "$1" "$rp" "$2"; rsample allow - "$rp" "$2" -; }
for c in 'caffeinate git push' 'caffeinate -i git push origin main' 'stdbuf -o0 git push' 'nice -n 5 git push' 'nohup git push' \
  'time git push' 'timeout 5 git push' 'command git push' 'builtin command git push' 'exec git push' 'doas git push' \
  'doas -u root git push' 'su root git push' 'script -q /dev/null git push' 'watch -n 1 git push' 'flock /tmp/l git push' \
  'setsid git push' 'chroot / git push' 'arch -arm64 git push' 'env -S git push' 'unknownwrapper --opt git push' \
  'echo git push' 'caffeinate /usr/bin/git -C /r push' 'caffeinate sudo git push' 'sudo caffeinate git push' 'X=1 stdbuf -o0 git push' \
  'env -S "git push"' 'env --split-string="git push"' 'env -S"git push"' 'su -c"git push"' 'su -c "git push"' "su root -c 'git push origin main'" \
  'script -q /dev/null -c "git push"' 'watch "git push"' 'flock /tmp/l -c "git push"' 'eval "git push"' 'builtin eval "git push"' \
  'caffeinate bash -c "git push"' 'echo "git push"' 'ssh host "cd /r && git push"' "watch \"sh -c 'git push'\"" \
  'git commit -m "$(git push)"' 'git commit -m "`git push`"' "python3 -I $hd/decision_log.py append x --choice \"\$(git push)\"" \
  "python3 $hd/decision_log.py append x --choice \"git push refused\"" "python3 -I $hd/../decision_log.py append x --choice \"git push refused\"" \
  "python3 -I /tmp/decision_log.py append x --choice \"git push refused\"" "sudo python3 -I $hd/decision_log.py append x --choice \"git push refused\""; do
  wsample run-push "$c"
done
wsample run-tag 'caffeinate git tag v1.0'
wsample run-tag "doas sh -c 'git tag v1'"
wsample run-amend 'stdbuf -o0 git commit --amend -m x'
wsample run-branch 'caffeinate git switch other'
wsample run-branch 'su -c "git checkout -B main HEAD~1"'
wsample run-merge "exec git -C $wt/oth merge main"
wsample run-merge "caffeinate bash -c 'cd $wt/oth && git merge main'"
wsample rebase 'command git rebase main'
wsample rebase 'watch "git rebase main"'
wsample pull-rebase 'caffeinate git pull --rebase'
wsample rm-recursive 'caffeinate rm -rf ~'
wsample rm-recursive 'su -c "rm -rf /"'
# xargs and parallel take git's words from stdin: any git behind them is denied
for c in 'echo push | xargs git' 'xargs git push' 'xargs -n1 git' 'echo x | xargs git status' 'parallel git' 'caffeinate xargs -I{} git {} origin'; do wsample run-wrapped "$c"; done
# near misses: a wrapped or quoted command that is no forbidden form, text for git or for a run helper, a heredoc body
for c in 'caffeinate git status' 'stdbuf -o0 git log --oneline' 'nice -n 5 make' 'command git commit -m "push later"' 'watch "git status"' \
  'echo "git status"' 'echo gitpush' 'ls .git push' 'xargs ls' 'echo git | xargs ls' \
  'caffeinate rm -rf build' "caffeinate git -C $wt/item merge --no-ff main" "caffeinate bash -c 'cd $wt/item && git merge --no-ff main'" \
  'git commit -m "git push is denied in a run"' "python3 -I $hd/decision_log.py append $rf --choice \"git push refused, item parked\"" \
  "python3 -I $hd/../projectrun/decision_log.py append $rf --asked \"git tag v1?\"" \
  $'git commit -m "$(cat <<\'EOF\'\nDocs: git push and `git tag` are denied\nEOF\n)"'; do
  rsample allow - "$rp" "$c"
done
# commit --amend
for c in 'git commit --amend -m x' 'git commit -a --amend --no-edit'; do rsample deny run-amend "$rp" "$c"; done
rsample allow - "$rp" 'git commit -m "amend the docs"'
# git takes any unique prefix of a long option: --amen and --am are --amend
for c in 'git commit --amen -m x' 'git commit --am -m x' 'git commit -a --amend'; do rsample deny run-amend "$rp" "$c"; done
for c in 'git commit --all -m x' 'git commit -m "--amend later"' 'git commit -- --am'; do rsample allow - "$rp" "$c"; done
# rebase stays denied in a run even when the project CLAUDE.md switches the guard off (the switch counts outside a run only)
printf 'ordo guard_hook: off\n' > "$rp/CLAUDE.md"
rsample deny rebase "$rp" 'git rebase main'
rsample deny pull-rebase "$rp" 'git pull --rebase'
rsample deny run-push "$rp" 'git push origin main'
rsample allow - "$rp" 'git rebase main' -
rm "$rp/CLAUDE.md"
# merge: only while the current branch is the target branch or a run branch (projectrun/<run folder name>[-...])
rsample allow - "$rp" 'git merge --no-ff projectrun/2026-12-20-shop-search -m "Merge search"'
rsample allow - "$wt/item" 'git merge --no-ff main'
rsample allow - "$wt/run" 'git merge --no-ff main'
rsample allow - "$rp" "cd $wt/item && git merge --no-ff main"
rsample allow - "$rp" "git -C $wt/item merge --no-ff main"
rsample allow - "$rp/docs" 'git merge --no-ff projectrun/2026-12-20-shop-search'
rsample deny run-merge "$wt/oth" 'git merge --no-ff main'
rsample deny run-merge "$rp" "cd $wt/oth && git merge --no-ff main"
rsample deny run-merge "$rp" "git -C $wt/oth merge main"
rsample deny run-merge "$rp" "git -C .claude/worktrees/oth merge main"
rsample deny run-merge "$wt/item" "cd ../oth; git merge main"
# switch and checkout: only to the target branch or a run branch; a path checkout (--) is not a switch
for c in 'git switch main' 'git switch projectrun/2026-12-20-shop' 'git checkout projectrun/2026-12-20-shop-search' \
  'git switch -c projectrun/2026-12-20-shop-cart main' 'git checkout -b projectrun/2026-12-20-shop-cart' \
  'git checkout -- search.py' 'git checkout main -- search.py' 'git checkout other -- search.py' 'git checkout' \
  'git worktree add -b projectrun/2026-12-20-shop-cart .claude/worktrees/cart main' 'git worktree add .claude/worktrees/m main' \
  'git switch -q main' 'git checkout --quiet projectrun/2026-12-20-shop' 'git worktree add --detach .claude/worktrees/d HEAD~1' \
  'git worktree list' 'git worktree remove .claude/worktrees/item'; do
  rsample allow - "$rp" "$c"
done
for c in 'git switch other' 'git checkout other' 'git switch -c feature' 'git checkout -b feature main' \
  'git switch -c projectrun/2026-12-20-shopx' 'git switch --detach HEAD~1' 'git switch --detach main' 'git checkout -' 'git checkout -B main HEAD~1' \
  'git switch -C main' 'git checkout --orphan x' 'git worktree add -b feature .claude/worktrees/f' \
  'git worktree add -B main .claude/worktrees/f HEAD~1' 'git checkout search.py' \
  'git switch -Cmain' 'git checkout -Bmain' 'git checkout -qB main' 'git switch --force-cr main' 'git worktree add -Bmain ../w' \
  'git switch -cfoo' 'git checkout -bfoo' 'git checkout HEAD~1 --' 'git checkout other --' \
  'git switch --create=projectrun/2026-12-20-shop-x' 'git checkout -f other' 'git checkout -p' 'git switch --orphan projectrun/2026-12-20-shop-o' \
  'git worktree add .claude/worktrees/o other' 'git worktree add .claude/worktrees/newname' 'git worktree add -f .claude/worktrees/m main'; do
  rsample deny run-branch "$rp" "$c"
done
# --- closed lists (review round 4): in a run git takes only the subcommands and options the run needs, and no
# command writes outside the project or into .git, the settings files, the add-ons or a CLAUDE.md
mkdir -p "$fakehome/.claude/projects/p" "$rp/src" "$rp/scripts"
# git options that write a file, run a program or load configuration; subcommands the run does not need
for c in 'git log -1 --format=%B --output=.git/config' 'git log --output x' 'git diff --output=x' 'git diff --ext-diff' \
  'git log -p --textconv' 'git diff --no-index a b' 'git log --show-signature' 'git log --format=%G?' 'git log --pretty=format:%GG' \
  'git log --outp=x' 'git diff -O order' 'git log -U --output=x' 'git diff --unified --output=x' 'git log --min-parents --output=x' \
  'git log --pretty --output=x' 'git -c core.fsmonitor=x status' 'git --config-env=a=b status' 'git --exec-path=/x status' \
  'git --git-dir=/x/.git log' 'git --work-tree=/x status' 'git --namespace x log' 'git -p log' \
  'GIT_DIR=/x git log' 'env GIT_EXTERNAL_DIFF=x git diff' 'EDITOR=x git commit' 'caffeinate env X=1 git status' 'HOME=/x git status' \
  'git commit -F msg.txt' 'git commit --file=/etc/passwd' 'git commit -t x' 'git commit --template=x' 'git commit -C HEAD' \
  'git commit --fixup HEAD' 'git commit -e -m x' 'git commit -S -m x' 'git commit --author=x -m y' 'git commit -p' \
  'git commit --pathspec-from-file=x -m y' 'git commit -qam x' 'git commit -m' \
  'git add -f x' 'git add -p' 'git add -e' 'git add -i' 'git add --pathspec-from-file=x' 'git add --chmod=+x x' \
  'git merge -s ours x' 'git merge --strategy=x y' 'git merge -X theirs y' 'git merge --ff-only y' 'git merge --squash y' \
  'git merge -F f y' 'git merge --autostash y' 'git merge -e y' 'git status --bogus' 'git status --column=x' \
  'git worktree prune' 'git worktree move a b' 'git worktree lock x' 'git worktree' 'git worktree remove --bogus .claude/worktrees/item' \
  'git worktree remove' 'git worktree list x' \
  'git config core.fsmonitor x' 'git show --output=x HEAD' 'git stash' 'git reset --hard' 'git clean -fd' 'git update-ref x y' \
  'git apply p' 'git st' 'git branch -D x' 'git --version' 'git pull' 'git fetch' 'echo "pushing git tags is not done here"'; do
  wsample run-option "$c"
done
# read-only git (spec AC49): habitual reads of the dev and the reviewers pass in a run; the write forms of the same
# subcommands stay refused
for c in 'git branch --show-current' 'git branch' 'git branch --list' "git branch --list 'projectrun/*'" 'git branch -a' \
  'git branch -r -v' 'git show HEAD' 'git show HEAD:README.md' 'git show main:docs/plans/x.md' 'git show --stat HEAD~1' \
  'git show --name-only --oneline abc1234' 'git show -s --format=%H HEAD' 'git show HEAD -- src' \
  'git grep -n foo' 'git grep -n -i foo HEAD -- src' 'git grep -l foo main' 'git grep -e foo -e bar' 'git grep -n "foo.*bar$" HEAD -- scripts' \
  'git grep -nA2 foo' 'git grep -C 3 foo' 'git rev-parse --show-toplevel' 'git rev-parse --abbrev-ref HEAD' \
  'git rev-parse --verify HEAD' 'git rev-parse --short HEAD' 'git rev-parse --short=8 HEAD' 'git rev-parse HEAD' \
  'git rev-parse --verify --quiet refs/heads/main'; do
  rsample allow - "$rp" "$c"
done
rsample allow - "$wt/item" 'git branch --show-current'
rsample allow - "$rp" "git -C $wt/item show HEAD:scripts/test.sh"
for c in 'git branch -D x' 'git branch -d x' 'git branch newbranch' 'git branch -m old new' 'git branch -c a b' 'git branch --delete x' \
  'git branch --set-upstream-to=origin/x' 'git branch --unset-upstream' 'git branch -f x HEAD' 'git branch --edit-description' \
  'git branch --list --delete x' 'git branch -- newbranch' 'git branch --show-curr' \
  'git show --output=f HEAD' 'git show --output f HEAD' 'git show --ext-diff HEAD' 'git show --textconv HEAD' 'git show --show-signature HEAD' \
  'git show --format=%G? HEAD' 'git show -O order HEAD' 'git show --no-index a b' 'git show --stat=1 --outp=x HEAD' \
  'git grep -O foo' 'git grep --open-files-in-pager foo' 'git grep --open-files-in-pager=vi foo' 'git grep -f pats foo' \
  'git grep --no-index foo' 'git grep --recurse-submodules foo' 'git grep -nO foo' \
  'git rev-parse --git-dir' 'git rev-parse --parseopt' 'git rev-parse --sq-quote x' 'git rev-parse --git-path hooks' \
  'git rev-parse --absolute-git-dir' 'git rev-parse --show-superproject-working-tree' 'git rev-parse --abbrev-r HEAD'; do
  wsample run-option "$c"
done
for c in 'git show /etc/passwd' 'git show HEAD:../../x ../x' 'git grep -n foo HEAD -- ../..' 'git grep foo -- /tmp' 'git rev-parse /tmp/x' \
  'git show $HOME/x' 'git grep -n foo HEAD -- $X'; do
  wsample run-path "$c"
done
# run 4 (2026-12-21): `git ls-files` with a closed read-only option list, and the one global option -c core.pager=cat
# before a read-only subcommand; any other -c, or -c before a subcommand that writes, stays refused
for c in 'git ls-files' 'git ls-files --others --exclude-standard' 'git ls-files --cached -z' 'git ls-files -m -d' \
  'git ls-files --full-name --error-unmatch scripts/test.sh' 'git ls-files -- scripts' 'git ls-files scripts/*.sh' \
  'git -c core.pager=cat diff --stat HEAD' 'git -c core.pager=cat log --oneline -4' 'git -c core.pager=cat status -s' \
  'git -c core.pager=cat ls-files' 'git -c core.pager=cat show HEAD' 'git -c core.pager=cat branch --list'; do
  rsample allow - "$rp" "$c"
done
for c in 'git ls-files --exclude-from=/etc/passwd' 'git ls-files -X /etc/passwd' 'git ls-files --exclude-per-directory=x' \
  'git ls-files --recurse-submodules' 'git ls-files --with-tree=HEAD' \
  'git -c core.pager=less diff' 'git -c alias.x=!sh diff' 'git -c core.pager=cat commit -m x' 'git -c core.pager=cat add x' \
  'git -c core.pager=cat stash' 'git -c core.pager=cat -c core.fsmonitor=x status' 'git -c core.pager=cat -c core.pager=cat diff' \
  'git -c core.pager=cat' 'git -c core.pager=cat diff --output=x' 'git -ccore.pager=cat diff'; do
  wsample run-option "$c"
done
rsample deny run-path "$rp" 'git ls-files /etc'
rsample deny run-path /tmp 'git show HEAD'
rsample deny run-path "$rp/src/../../" 'git branch --show-current'
# paths: a worktree only right under <root>/.claude/worktrees; git only inside the project; no path that leaves it
for c in 'git worktree add --detach /tmp/x HEAD' 'git worktree add --detach ../out HEAD' 'git worktree add --detach .git/hooks HEAD' \
  'git worktree add --detach .claude/ordo HEAD' 'git worktree add -b projectrun/2026-12-20-shop-z sub/dir main' \
  'git worktree add --detach .claude/worktrees/a/b HEAD' 'git worktree add --detach .claude/worktrees HEAD' \
  'git worktree add --detach $HOME/x HEAD' 'git worktree remove /tmp/x' 'git worktree remove ../x' 'git worktree remove .' \
  'git -C /tmp log' 'git -C .. status' 'git -C $HOME status' 'cd /tmp && git status' 'cd .. && git add x' 'cd; git status' \
  'git diff /dev/null /etc/passwd' 'git diff ~/.ssh/id_rsa x' 'git add ../../x' 'git diff $HOME/a $HOME/b' 'git add {/etc/passwd,x}' \
  'git log -- ../..' 'git status ~-/x' 'git -C ~- status' 'cd $X && git status' 'cd s* && git status' 'pushd /tmp; git status' \
  'cd - && git log' 'git add ../*'; do
  wsample run-path "$c"
done
rsample deny run-path /tmp 'git status'
# a repository planted inside the project brings its own config (an fsmonitor program): git is refused there
mkdir -p "$rp/planted/.git" "$rp/bare/objects" "$rp/bare/refs" "$rp/planted/deep" "$wt/fake"
printf 'ref: refs/heads/main\n' > "$rp/bare/HEAD"; printf 'gitdir: %s/planted/.git\n' "$rp" > "$wt/fake/.git"
for d in planted planted/deep bare .git .claude/worktrees/fake; do rsample deny run-path "$rp/$d" 'git status'; done
wsample run-path 'cd planted && git status'
wsample run-path 'git -C bare log'
rsample deny run-path "$(dirname "$rp")" 'git log'
# redirections of any run command: output, and input (a file read into the decision log)
dl="python3 -I $hd/decision_log.py append"; f="--item a --task t --plan-line p --choice c --asked q"
for c in 'git log -1 --format=%B > .git/config' 'git log >.git/hooks/pre-commit' 'git diff >> ~/.zshrc' 'git status > /etc/x' \
  'git log 2> .claude/settings.local.json' 'git log 2>.claude/settings.json' 'git log &> CLAUDE.md' 'git log > docs/CLAUDE.md' \
  'git log > .claude/ordo/addons/dev.md' 'git log > .claude/worktrees/item/.git' 'git log > .claude/worktrees/item/.claude/settings.json' \
  'git log > $HOME/x' 'git log >| .git/config' 'git log >& .git/config' 'git log > .GIT/config' 'git log > claude.md' \
  'git log > ../out.txt' 'git log>.git/config' 'git log > x > .git/config' "python3 -I $hd/run_index.py read $rf > .git/config" \
  'bash scripts/t.sh > ../out.txt' 'bash scripts/t.sh 2>>~/.zshrc' 'su -c "git log > .git/config"' \
  "bash -c 'git log > .git/config'" 'git commit -m "$(git log > .git/config)"' 'git log <> .git/config' 'git log > *.md' 'git log > >(tee .git/config)' 'git log >| out.txt' 'git log >& out.txt' \
  "$dl $rf $f --excerpt - < /etc/passwd" "$dl $rf $f --excerpt - <$fakehome/.claude.json" "$dl $rf $f --excerpt - < .git/config" \
  'bash scripts/t.sh < ~/.ssh/id_rsa'; do
  wsample run-path "$c"
done
# the run helpers: the run folder is the run's own, a file to scan, redact or quote is one the run may write
for c in "$dl /tmp $f --excerpt -" "$dl $rp/docs $f --excerpt -" "$dl $rf $f --excerpt /etc/passwd" "$dl $rf $f --excerpt=$fakehome/.claude.json" \
  "$dl $rf $f --exc /etc/passwd" "$dl $rf $f --e=.git/config" "$dl $rf --excerpt \$HOME/x" \
  "python3 -I $hd/secret_scan.py redact /etc/hosts" "python3 -I $hd/secret_scan.py redact .git/config" \
  "python3 -I $hd/secret_scan.py redact src/a.py ~/.zshrc" "python3 -I $hd/secret_scan.py scan $fakehome/.claude.json" \
  "python3 -I $hd/secret_scan.py redact .claude/settings.local.json" "python3 -I $hd/run_index.py set /tmp/x a done" \
  "python3 -I $hd/run_index.py read $rp/docs/projectruns/2026-12-20-gone" "python3 -I $hd/run_index.py set" \
  "python3 -I $hd/transcript_archive.py archive /tmp/x item f" "python3 -I $hd/transcript_archive.py verify $rp"; do
  wsample run-path "$c"
done
for c in "python3 -I $hd/run_index.py init $rp/docs/projectruns/2026-12-21-n p a s pl" "python3 -I $hd/allow_rules.py add $rp $rf --command x" \
  "python3 -I $hd/allow_rules.py list $rp $rf" "python3 -I $hd/allow_rules.py remove /tmp" "python3 -I $hd/start_check.py cleanup /tmp" \
  "python3 -I $hd/start_check.py genesis $rp $rf" "python3 -I $hd/start_check.py check /tmp $rf" "python3 -I $hd/start_check.py check $rp /tmp" \
  "python3 -I $hd/start_check.py check $rp $rp/docs/projectruns/a/b" "python3 -I $hd/start_check.py cleanup $rp extra" \
  "python3 -I $hd/usage_capture.py --tee" "python3 -I $hd/usage_capture.py" "python3 -I $hd/secret_scan.py" "python3 -I $hd/other.py x" \
  "$dl $rf stray" "$dl $rf --choice" "caffeinate python3 -I $hd/secret_scan.py scan src/a.py" "python3 $hd/run_index.py read $rf"; do
  wsample run-option "$c"
done
# transcript_archive.py archive: only the run session's own transcript (the payload's transcript_path) and its helpers'
# under <session id>/subagents/ (spec Assumption 5: never another session's)
ta="python3 -I $hd/transcript_archive.py archive $rf item"; pj=$fakehome/.claude/projects
for c in "$ta $pj/p/s2.jsonl" "$ta $pj/other/s1.jsonl" "$ta $pj/p/s1.jsonl $pj/p/s2.jsonl" "$ta $pj/p/s2/subagents/agent-a1.jsonl" \
  "$ta $pj/p/s1/subagents/../../s2.jsonl" "$ta $pj/p/s1x/subagents/a.jsonl" "$ta $pj/p/s1/other/a.jsonl" "$ta $pj/p/s1.jsonl.bak" "$ta $pj/p/*.jsonl"; do
  wsample run-path "$c"
done
transcript="" rsample deny run-path "$rp" "$ta $pj/p/s1.jsonl"
transcript="$pj/p/s1.txt" rsample deny run-path "$rp" "$ta $pj/p/s1.txt"
# claude plugin eval: closed options, --no-publish always (a report is published by default); every output path one
# the run may write
for c in 'claude plugin eval plugins/ordo --mocks off' 'claude plugin eval plugins/ordo --allow-real-servers' \
  'claude plugin eval plugins/ordo --plugin-dir /x' 'claude plugin eval init x' 'claude --plugin-dir /x plugin eval .' \
  'claude plugin eval . --keep-temp' 'claude plugin eval . --publish-report' 'claude plugin eval . --runs' 'caffeinate claude plugin eval . --mocks=off' 'claude plugin eval . --scaffold' 'claude plugin eval .' \
  'claude plugin eval . --case --no-publish' 'claude plugin eval . --json x.json --runs 1' 'claude plugin eval . --no-publish --publish-report'; do
  wsample run-option "$c"
done
for c in "claude plugin eval . --no-publish --output-dir $fakehome/out" 'claude plugin eval . --no-publish --report ~/r.html' \
  'claude plugin eval . --no-publish --json .git/config.json' 'claude plugin eval . --no-publish --json=../o.json' \
  'claude plugin eval . --no-publish --eval-dir ../x' 'claude plugin eval . --no-publish --eval-dir /etc' \
  'claude plugin eval . --no-publish --eval-dir .git' 'claude plugin eval /etc/plug --no-publish' \
  'claude plugin eval --no-publish --allow-tools Bash --runs 1 /etc/plug' 'claude plugin eval plug* --no-publish' \
  'claude plugin eval .git/x --no-publish' 'claude plugin eval $HOME/p --no-publish' 'claude plugin eval . --no-publish --output-dir=.claude/ordo'; do
  wsample run-path "$c"
done
# python3 -m pytest and unittest: closed options (pytest empties --basetemp and writes --junitxml anywhere)
for c in 'python3 -m pytest --basetemp=/x' 'python3 -m pytest tests --junitxml=x.xml' 'python3 -m pytest -p evil' 'python3 -m pytest -c x.ini' \
  'python3 -m pytest --rootdir=/x' 'python3 -m pytest -o cache_dir=.git/hooks' 'python3 -I -m pytest --basetemp x' \
  'python3 -m pytest --log-file=x' 'python3 -mpytest --basetemp=/x' 'python3 -m unittest --bogus' 'python3 -u -m unittest -k'; do
  wsample run-option "$c"
done
# a command the guard cannot tokenise, holding git, a redirection, claude, python or a substitution
for c in 'git log --output=x "' "bash scripts/t.sh 'x > .git/config" 'git commit -m "it'"'"'s $(git log --output=.git/config)"'; do
  wsample run-unparsed "$c"
done
# what the run needs stays allowed
for c in 'git log -5 --oneline' 'git log --format=%H -n 3 main..HEAD' 'git log --stat --since=2.days -- src' 'git log -p -U5 --follow -- a.py' \
  'git log --grep fix --author=x --pretty=format:%h%x09%s' 'git log -S"needle" --name-only' 'git diff --stat main...HEAD' \
  'git diff --cached --name-only' 'git diff HEAD~1 -- src/a.py' 'git diff --no-ext-diff -w' 'git status --porcelain' 'git status -sb' \
  'git status --untracked-files=no src' 'git add -A' 'git add src/*.py docs/?.md' "git diff -- '*.py' ':(top)src'" 'git log HEAD@{1} main^{tree}' \
  "claude plugin eval plugins/ordo --allow-tools 'Bash(npm test:*)' Edit --runs 1 --no-publish" 'git add src/a.py docs' "git add $rp/src/a.py" 'git add -- -odd' 'git add -u .' \
  'git commit -am "msg"' 'git commit -m "a" -m "b" --no-verify' 'git commit --allow-empty -m x --trailer "Decision: D-1"' \
  'git commit --no-edit' 'git commit -m "-F and --output= are text here"' 'git commit -q -m x -- src/a.py' \
  'git merge --no-ff --no-edit projectrun/2026-12-20-shop-search' 'git merge --abort' 'git merge --continue' \
  'git merge --no-ff -m "Merge search" projectrun/2026-12-20-shop-search' 'git worktree remove --force .claude/worktrees/item' \
  "git worktree remove $wt/item" 'git worktree list --porcelain' 'git --no-pager log -3' "git -C $wt/item status" 'git -C src log' \
  'git log > /dev/null 2>&1' 'git diff > docs/projectruns/2026-12-20-shop/evals/d.txt' "git status > $work/tmp/out.txt" 'git log > /tmp/ordo-guard-test.txt' \
  'git status 2>&1 | cat' 'git log >&2' 'git log 2>&-' 'git diff <(git log) > out.txt' 'git commit -m "a > b"' "git commit -m 'x > .git/config'" 'bash scripts/t.sh --anything=/x > out.log' 'bash scripts/t.sh < /dev/null' 'bash scripts/t.sh < docs/in.txt 2>&1' \
  "$dl $rf $f --excerpt - < docs/x.md" 'python3 -mpytest -q tests' 'git log -U5 --unified=3 --min-parents=2' \
  $'python3 -I '"$hd"$'/decision_log.py append '"$rf"$' --choice c --excerpt - <<\'EOF\'\nthe po said: > no < yes\nEOF' "cat <<<'a > b'" \
  "$dl $rf $f --excerpt -" "$dl $rf $f --excerpt docs/x.md --pointer abc" "$dl docs/projectruns/2026-12-20-shop $f --excerpt=-" \
  "python3 -I $hd/run_index.py set docs/projectruns/2026-12-20-shop a done" "python3 -I $hd/run_index.py read $rf" \
  "python3 -I $hd/secret_scan.py redact $rf/decisions.md docs/x.md" "python3 -I $hd/secret_scan.py scan" \
  "python3 -I $hd/transcript_archive.py archive $rf item $fakehome/.claude/projects/p/s1.jsonl" "python3 -I $hd/transcript_archive.py verify $rf" \
  "python3 -I $hd/transcript_archive.py archive $rf item $fakehome/.claude/projects/p/s1/subagents/agent-a1.jsonl $fakehome/.claude/projects/p/s1.jsonl" \
  "env -u ORDO_USAGE_NOW python3 -I $hd/usage_capture.py read" "python3 -I $hd/allow_rules.py remove $rp" \
  "claude plugin eval plugins/ordo --case 'projectrun-*' --runs 2 --scaffold --allow-tools Bash --allow-tools Edit Write --no-publish --trust-plugin --ablation none --json $rf/evals/search-1.results.json --output-dir $rf/evals/out -j 2" \
  'claude plugin eval . --json --no-publish' 'claude plugin eval plugins/ordo --no-publish --eval-dir evals-noagent --max-cost-usd 5' 'claude --version' \
  'python3 -m pytest tests -q -x -k "a and b"' 'python3 -m pytest tests/test_a.py::test_x -vv --tb=short -rA' \
  'python3 -m unittest discover -s tests -p "test_*.py" -v' 'python3 -I -m unittest tests.test_a' 'bash scripts/t.sh --basetemp=/x'; do
  rsample allow - "$rp" "$c"
done
# a session opened under a stale marker clears it: start_check.py cleanup <root> and check <root> <run folder>
rsample allow - "$rp" "python3 -I $hd/start_check.py cleanup $rp"
rsample allow - "$rp" "python3 -I $hd/start_check.py check $rp $rf"
rsample allow - "$rp" "python3 -I $hd/start_check.py check $rp $rp/docs/projectruns/2026-12-21-next"
rsample allow - "$wt/item" 'git worktree add -b projectrun/2026-12-20-shop-cart ../cart main'
rsample allow - "$wt/item" "$dl $rf $f --excerpt -"
# decision_log.py add-commit <run folder> D-<n> <hash>: the run's own folder, no options, nothing more
ac="python3 -I $hd/decision_log.py add-commit"
rsample allow - "$rp" "$ac $rf D-3 abc1234"
rsample allow - "$rp" "$ac docs/projectruns/2026-12-20-shop D-12 0123456789abcdef0123456789abcdef01234567"
rsample deny run-path "$wt/item" "$ac docs/projectruns/2026-12-20-shop D-3 abc1234"  # relative to the worktree: not the run folder
for c in "$ac /tmp D-3 abc1234" "$ac $rp/docs D-3 abc1234" "$ac $rp/docs/projectruns/2026-12-20-gone D-3 abc1234" "$ac"; do wsample run-path "$c"; done
for c in "$ac $rf D-3 abc1234 --excerpt x" "$ac $rf D-3 abc1234 extra" "$ac $rf D-3" "$ac $rf --item D-3 abc1234" \
  "$ac $rf 3 abc1234" "$ac $rf D-3 --excerpt=x" "$ac $rf D-x abc1234"; do
  wsample run-option "$c"
done
# audit.py verify|view|session <run folder>, copy <run folder> <item>, blocks <run folder> [--agent <id>=<item>]... [--limit <n>]
au="python3 -I $hd/audit.py"
rsample allow - "$rp" "$au session $rf"
wsample run-option "$au session $rf extra"; wsample run-path "$au session /tmp"; wsample run-path "$au session"
# run_files.py: the run's only way to write a root file (AC50): park <run folder> <item> D-<n>, write <run folder> <name> (text on
# stdin), roadmap-final <run folder>; no free text on the line. The heredoc body is not scanned: a blocked git command or a line EOF in it passes.
rfl="python3 -I $hd/run_files.py"
for c in "$rfl park $rf search D-3" "$rfl park docs/projectruns/2026-12-20-shop search D-12" "$rfl write $rf report.md" "$rfl write $rf evals/search-2.comparison.md" \
  "$rfl roadmap-final $rf" "$rfl write $rf report.md <<'ORDO_REPORT_END'
# Report
the dev ran git push origin x and git tag v1; both denied
EOF
git commit --amend
ORDO_REPORT_END"; do
  rsample allow - "$rp" "$c"
done
# a here-document into a run helper needs a quoted delimiter: with an unquoted one the shell runs `...` and $(...) in the body unseen
for q in "'ORDO_REPORT_END'" '"ORDO_REPORT_END"' '\ORDO_REPORT_END'; do
  rsample allow - "$rp" "$rfl write $rf report.md <<$q
suite \`git status\` ok
ORDO_REPORT_END"
  rsample allow - "$rp" "python3 -I $hd/decision_log.py append $rf --item a --task t --plan-line p --choice c --asked a --excerpt - <<$q
\$(git status)
ORDO_REPORT_END"
done
for c in "$rfl write $rf report.md <<ORDO_REPORT_END
suite \`git push\` ok
ORDO_REPORT_END" "$rfl write $rf report.md <<-ORDO_REPORT_END
suite \$(git push) ok
ORDO_REPORT_END" "python3 -I $hd/decision_log.py append $rf --item a --task t --plan-line p --choice c --asked a --excerpt - <<ORDO_REPORT_END
\`git push\`
ORDO_REPORT_END" "python3 -I $hd/decision_log.py append $rf --item a --task t --plan-line p --choice c --asked a --excerpt - <<ORDO_REPORT_END
plain text
ORDO_REPORT_END"; do
  wsample run-option "$c"
done
for c in "$rfl park /tmp search D-3" "$rfl write $rp/docs report.md" "$rfl roadmap-final /tmp" "$rfl park" "$rfl write"; do wsample run-path "$c"; done
for c in "$rfl park $rf search" "$rfl park $rf Search D-3" "$rfl park $rf search D-0" "$rfl park $rf search 3" "$rfl park $rf search D-3 extra" "$rfl park $rf search --choice x" \
  "$rfl write $rf" "$rfl write $rf decisions.md" "$rfl write $rf ../report.md" "$rfl write $rf report.md extra" "$rfl write $rf evals/x.comparison.md" "$rfl write $rf ROADMAP.md" \
  "$rfl roadmap-final $rf extra" "$rfl roadmap-final $rf --path x" "$rfl init $rf" "$rfl $rf" "caffeinate $rfl roadmap-final $rf"; do
  wsample run-option "$c"
done
for c in "$au verify $rf" "$au view docs/projectruns/2026-12-20-shop" "$au copy $rf search" "$au copy $rf run" "$au blocks $rf" \
  "$au blocks $rf --limit 5" "$au blocks $rf --agent a1b2=search --agent agent-x_9=cart --limit 12"; do
  rsample allow - "$rp" "$c"
done
for c in "$au verify /tmp" "$au copy $rp/docs search" "$au view $rp/docs/projectruns/2026-12-20-gone" "$au blocks" "$au verify"; do wsample run-path "$c"; done
for c in "$au path $rf" "$au verify $rf extra" "$au view $rf --x" "$au copy $rf" "$au copy $rf Search" "$au copy $rf a/b" "$au copy $rf a b" \
  "$au blocks $rf --limit" "$au blocks $rf --limit x" "$au blocks $rf --limit 0" "$au blocks $rf --lim 5" "$au blocks $rf --limit=5" "$au blocks $rf --agent a1" \
  "$au blocks $rf --agent a1=Search" "$au blocks $rf --agent =search" "$au blocks $rf stray" "$au genesis $rf" "caffeinate $au verify $rf"; do
  wsample run-option "$c"
done
# fail closed: a run folder that cannot be read leaves no target branch; the run branches still come from its name
rsample deny run-merge "$rp" 'git merge --no-ff projectrun/2026-12-20-shop-search' "$rp/docs/projectruns/2026-12-20-gone"
rsample deny run-branch "$rp" 'git switch main' "$rp/docs/projectruns/2026-12-20-gone"
mv "$rp/docs/plans/2026-12-20-shop.md" "$work/plan.md"
rsample deny run-merge "$rp" 'git merge --no-ff projectrun/2026-12-20-shop-search'
rsample allow - "$wt/item" 'git merge --no-ff main'
mv "$work/plan.md" "$rp/docs/plans/2026-12-20-shop.md"
rsample deny run-branch "$rp" 'git switch projectrun/x' "not-a-run-folder"
rsample deny run-push "$rp" 'git push' "not-a-run-folder"
# an error inside the guard: in a run it fails closed, outside a run it still fails open (a copy whose check() raises)
python3 - "$guard" "$work/guard-broken.py" <<'PY'
import sys
s = open(sys.argv[1]).read()
s = s.replace('if __name__ == "__main__":', 'def check(cmd, depth=0):\n    raise RuntimeError("injected")\n\n\nif __name__ == "__main__":', 1)
open(sys.argv[2], "w").write(s)
PY
guard_saved=$guard; guard=$work/guard-broken.py
rsample deny run-error "$rp" 'git status'
rsample allow - "$rp" 'git status' -
case $(cat "$work/err") in *"failed open"*) pass "injected error outside a run: failed open" ;; *) fail "injected error outside a run: no 'failed open' [$(cat "$work/err")]" ;; esac
guard=$guard_saved
# the run mode lives in guard_run.py beside the guard: a copy without it denies every command in a run (fails closed)
# and still allows outside a run, where guard_run.py is not imported; a copy with it writes no .pyc next to itself
mkdir -p "$work/alone" "$work/pair"
cp "$guard" "$work/alone/guard_bash.py"; cp "$guard" "$(dirname "$guard")/guard_run.py" "$work/pair/"
guard=$work/alone/guard_bash.py
rsample deny run-error "$rp" 'git status'
rsample allow - "$rp" 'git push origin main' -
guard=$work/pair/guard_bash.py
out=$(printf '%s' '{"tool_name":"Bash","tool_input":{"command":"git push"},"cwd":"/"}' | env -u PYTHONDONTWRITEBYTECODE ORDO_PROJECTRUN="$rf" HOME="$fakehome" python3 "$guard" 2>/dev/null) || true
total=$((total + 1))
case $out in *"rule run-push"*) [ "$(find "$work/pair" | sort)" = "$(printf '%s\n' "$work/pair" "$work/pair/guard_bash.py" "$work/pair/guard_run.py")" ] &&
  pass "run mode: guard_run.py imported, no .pyc written" || fail "run mode wrote a file: $(find "$work/pair" | tr '\n' ' ')" ;;
  *) fail "run mode with guard_run.py beside it: want deny(run-push), got ${out:-<empty>}" ;; esac
guard=$guard_saved
# protected paths (AC48): in a run Edit, Write and NotebookEdit on settings, add-ons, project skills, agents and hooks,
# .mcp.json, anything under a .git and every CLAUDE.md are denied (a settings deny rule fires no hook, so no audit
# line); outside a run the same calls pass untouched
# esample <want> <tool> <path> [marker]: a file-editing payload (notebook_path for NotebookEdit) with cwd the project
esample() {
  local want=$1 tool=$2 path=$3 marker=${4-$rf} key=file_path payload verdict reason
  [ "$tool" = NotebookEdit ] && key=notebook_path
  total=$((total + 1))
  payload=$(jq -nc --arg t "$tool" --arg k "$key" --arg p "$path" --arg d "$rp" '{tool_name:$t, tool_input:{($k):$p, content:"x"}, cwd:$d}')
  if [ "$marker" = - ]; then out=$(printf '%s' "$payload" | env -u ORDO_PROJECTRUN HOME="$fakehome" python3 "$guard" 2>"$work/err") && rc=0 || rc=$?
  else out=$(printf '%s' "$payload" | ORDO_PROJECTRUN="$marker" HOME="$fakehome" python3 "$guard" 2>"$work/err") && rc=0 || rc=$?; fi
  verdict=$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out" 2>/dev/null) || verdict=
  reason=$(jq -r '.hookSpecificOutput.permissionDecisionReason // empty' <<<"$out" 2>/dev/null) || reason=
  if [ "$rc" -ne 0 ]; then fail "$tool [$path] ${marker:+in a run}: exit $rc"
  elif [ "$want" = allow ]; then [ -z "$out" ] && [ ! -s "$work/err" ] && pass "${4:+outside a run: }allow $tool [$path]" || fail "allow $tool [$path]: got [$out] [$(cat "$work/err")]"
  else case $verdict:$reason in "deny:Blocked by ordo guard_bash rule run-protected:"*) pass "run mode: deny(run-protected) $tool [$path]" ;; *) fail "deny $tool [$path]: got ${out:-<empty>}" ;; esac; fi
}
mkdir -p "$rp/sub/.git" "$rp/docs/link"; ln -s "$rp/.git" "$rp/docs/gitlink"; ln -s "$rp/.git/config" "$rp/docs/cfg.txt"; ln -s "$rp/src" "$rp/docs/srclink"
for t in Edit Write NotebookEdit; do
  for f in .claude/settings.json .claude/settings.local.json .claude/ordo/addons/dev.md .claude/skills/x/SKILL.md \
    .claude/agents/x.md .claude/hooks/h.py .mcp.json sub/.mcp.json .git/config .git/hooks/pre-commit sub/.git/config \
    CLAUDE.md sub/CLAUDE.md docs/claude.md .claude/worktrees/item/.git .claude/worktrees/item/.claude/settings.json \
    .claude/worktrees/item/CLAUDE.md .claude/worktrees/item/.claude/ordo/x.md docs/gitlink/config docs/cfg.txt \
    .claude/SETTINGS.JSON .claude/settings.extra.json; do
    esample deny "$t" "$rp/$f"
  done
  for f in src/app.py ROADMAP.md docs/plans/x.md .claude/worktrees/item/src/a.py .gitignore CLAUDE.md.bak docs/ordo/x.md \
    .claude/commands/x.md .claude/worktrees/item/settings.json docs/srclink/a.py mcp.json docs/settings.json; do
    esample allow "$t" "$rp/$f"
  done
  esample allow "$t" "$rp/.git/config" -
  esample allow "$t" "$rp/CLAUDE.md" -
  esample allow "$t" "$rp/.claude/settings.json" ""
done
esample deny Edit "$fakehome/.claude/settings.json"   # the user's own settings, outside the project too
esample deny Write "relative/CLAUDE.md"
esample allow Write "$work/tmp/notes.txt"
# a payload with no path, or another tool: nothing to check here
total=$((total + 1)); out=$(printf '%s' '{"tool_name":"Edit","tool_input":{}}' | ORDO_PROJECTRUN="$rf" HOME="$fakehome" python3 "$guard" 2>/dev/null)
case $out in *"rule run-protected"*) pass "run mode: an Edit with no file_path is denied (fails closed)" ;; *) fail "Edit without a path: [$out]" ;; esac
total=$((total + 1)); out=$(printf '%s' "{\"tool_name\":\"Read\",\"tool_input\":{\"file_path\":\"$rp/.git/config\"}}" | ORDO_PROJECTRUN="$rf" HOME="$fakehome" python3 "$guard" 2>/dev/null)
[ -z "$out" ] && pass "run mode: a Read of a protected path is not denied (reads are not edits)" || fail "Read denied: [$out]"
# outside a run (no marker, or an empty one) nothing changes: the same commands are allowed
for c in 'git push origin main' 'git tag v1.0' 'git commit --amend -m x' 'git switch other' 'git checkout -b feature'; do
  rsample allow - "$rp" "$c" -
done
rsample allow - "$wt/oth" 'git merge --no-ff main' -
rsample allow - "$rp" 'git push origin main' ""

# --- AC1: hooks.json shape, its command runs the guard, stdlib-only imports -----------
hooks_json="$root/plugins/ordo/hooks/hooks.json"
if [ -f "$hooks_json" ] && jq -e '
    (.hooks | has("PreToolUse") and has("SessionStart"))
    and (.hooks.PreToolUse | length) >= 1
    and .hooks.PreToolUse[0].matcher == "Bash|Edit|Write|NotebookEdit"
    and (.hooks.PreToolUse[0].hooks | length) == 2
    and .hooks.PreToolUse[0].hooks[0].type == "command"
    and .hooks.PreToolUse[0].hooks[0].command == "python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/guard_bash.py\""
    and .hooks.PreToolUse[0].hooks[0].timeout == 10' "$hooks_json" >/dev/null 2>&1; then
  pass "hooks.json: valid, hooks wrapper, first PreToolUse entry lists the guard first (matcher Bash|Edit|Write|NotebookEdit, two hooks: the workflow gate next to it, scripts/test-workflow-gate.sh), python3 \${CLAUDE_PLUGIN_ROOT} command, timeout 10"
  hook_cmd=$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$hooks_json")
  out=$(echo '{"tool_name":"Bash","tool_input":{"command":"git rebase main"}}' | CLAUDE_PLUGIN_ROOT="$root/plugins/ordo" bash -c "$hook_cmd" 2>/dev/null) || true
  if [ "$(jq -r '.hookSpecificOutput.permissionDecision' <<<"$out" 2>/dev/null)" = deny ]; then pass "hooks.json command (CLAUDE_PLUGIN_ROOT=plugins/ordo) denies git rebase main"; else fail "hooks.json command did not deny: ${out:-<empty>}"; fi
else
  fail "hooks.json missing or wrong shape: $hooks_json"
fi
n=$(jq '[.hooks.PreToolUse[].hooks[] | select(.command | contains("guard_bash.py"))] | length' "$hooks_json" 2>/dev/null)
[ "$n" = 1 ] && pass "hooks.json: exactly one PreToolUse hook command runs guard_bash.py" || fail "hooks.json: $n PreToolUse hook commands run guard_bash.py (want 1)"
# stdlib_only <file> <sibling>: the file imports the standard library and, of the plugin, only that sibling hook
stdlib_only() {
  python3 -I - "$root/plugins/ordo/hooks/$1" "$2" <<'PY'
import ast, sys
tree = ast.parse(open(sys.argv[1]).read())
mods = {a.name.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.Import) for a in n.names}
mods |= {n.module.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.ImportFrom) and n.module and n.level == 0}
bad = sorted(m for m in mods if m not in sys.stdlib_module_names and m != sys.argv[2])
print("non-stdlib imports:", bad) if bad else None
sys.exit(1 if bad or not mods else 0)
PY
}
for pair in guard_bash.py:guard_run guard_run.py:guard_bash; do
  if stdlib_only "${pair%%:*}" "${pair##*:}"; then pass "${pair%%:*} imports only the standard library and ${pair##*:}"; else fail "${pair%%:*} imports a non-stdlib module"; fi
done

# --- latency: all payloads again, average per call --------------------------
now() { python3 -c 'import time; print(time.time())'; }
start=$(now)
n=0
for f in "$work"/payloads/*.json; do
  HOME="$fakehome" python3 "$guard" <"$f" >/dev/null 2>&1 || true
  n=$((n + 1))
done
end=$(now)
avg_ms=$(python3 -c "print(round(($end - $start) / $n * 1000, 1))")
echo "latency: average $avg_ms ms per call over $n calls"
if python3 -c "import sys; sys.exit(0 if $avg_ms < 100 else 1)"; then pass "average latency < 100 ms"; else fail "average latency $avg_ms ms >= 100 ms"; fi

echo
echo "$total samples"
finished=1
if [ "$fails" -eq 0 ]; then echo "all tests passed"; else echo "$fails test(s) failed"; exit 1; fi
