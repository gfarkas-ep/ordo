#!/bin/bash
# Tests for plugins/ordo/hooks/workflow_gate.py (the workflow gate's per-session record, `reset`, the switch).
# Free: a throwaway HOME, synthetic hook payloads on stdin, no network, no Claude run.
# Seams: the entry point (hook JSON on stdin -> exit code, stdout, stderr, the store under HOME) and the store helpers
# T1b and T2 call (record_writable, write_record, has_record, remove_record, gate_is_off), run from python3 -c.
# Set WORKFLOW_GATE=<path> to test another script.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
gate=${WORKFLOW_GATE:-$root/plugins/ordo/hooks/workflow_gate.py}
HOOKS=$(dirname "$gate")
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/wgate-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null || true
    command -v chflags >/dev/null && chflags -R nouchg "$work" 2>/dev/null
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

export HOME="$work/home"
mkdir -p "$HOME/.claude"
GLOBAL="$HOME/.claude/CLAUDE.md"
STORE="$HOME/.config/ordo/workflow-gate"
proj="$work/proj"
mkdir -p "$proj"

fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }

mode_of() { python3 -c 'import os,sys;print(oct(os.stat(sys.argv[1]).st_mode & 0o777)[2:])' "$1"; }
# code <session-id>: the record name, sha-256 of the session ID, first 16 hex (computed here, not by the hook)
code() { printf '%s' "$1" | python3 -c 'import hashlib,sys;print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest()[:16])'; }
rec() { printf '%s/%s' "$STORE" "$(code "$1")"; }
reset_store() { chmod -R u+rwx "$HOME/.config" 2>/dev/null; rm -rf "$HOME/.config"; }
# wg <function> [args...]: calls the helper, prints its return value (True, False, None)
wg() {
  python3 -I -c 'import sys;sys.dont_write_bytecode=True;sys.path.insert(0,sys.argv[1]);import workflow_gate as w;print(getattr(w,sys.argv[2])(*sys.argv[3:]))' "$HOOKS" "$@" 2>"$work/wgerr"
}

# ---- the store: folder 700, record 600, the record holds only the time
reset_store
r=$( (umask 000; wg write_record sid-one) )
if [ "$r" = True ] && [ -f "$(rec sid-one)" ] && [ "$(mode_of "$STORE")" = 700 ] && [ "$(mode_of "$(rec sid-one)")" = 600 ]; then
  pass "write_record creates the folder 700 and the record 600 (umask 000)"
else fail "store modes (r=$r dir=$(mode_of "$STORE" 2>/dev/null) file=$(mode_of "$(rec sid-one)" 2>/dev/null) err=$(cat "$work/wgerr"))"; fi
now=$(date +%s)
t=$(cat "$(rec sid-one)" 2>/dev/null)
if [[ "$t" =~ ^[0-9]+$ ]] && [ $((now - t)) -ge 0 ] && [ $((now - t)) -le 60 ] && ! grep -q sid-one "$(rec sid-one)"; then
  pass "the record holds only the time (epoch seconds), not the session ID"
else fail "record content: [$t]"; fi
[ "$(ls -A "$STORE")" = "$(code sid-one)" ] && pass "the store holds only the record (no temp file left)" || fail "store listing: $(ls -A "$STORE" | tr '\n' ' ')"
[ "$(wg has_record sid-one)" = True ] && [ "$(wg has_record sid-two)" = False ] && pass "has_record: true for the written session, false for another" || fail "has_record"
[ "$(wg record_writable sid-one)" = True ] && [ "$(ls -A "$STORE")" = "$(code sid-one)" ] && pass "record_writable: true for a 700 folder, no temp file left" || fail "record_writable on a good store"
[ "$(wg record_writable sid-two)" = True ] && [ "$(wg has_record sid-two)" = False ] && pass "record_writable makes no record" || fail "record_writable made a record"
# near miss: the existing usage-log folder (~/.config/ordo, 700) is reused, the store folder made inside it
reset_store; mkdir -p "$HOME/.config/ordo"; chmod 700 "$HOME/.config/ordo"; printf 'x\n' > "$HOME/.config/ordo/usage.jsonl"
[ "$(wg write_record sid-one)" = True ] && [ -f "$(rec sid-one)" ] && [ "$(cat "$HOME/.config/ordo/usage.jsonl")" = x ] && pass "an existing ~/.config/ordo is reused; usage.jsonl untouched" || fail "existing parent"

# ---- an unusable store: every helper says no, nothing is written
# unusable <label>: record_writable False, write_record False, has_record False, no record file
unusable() {
  local u w h e
  u=$(wg record_writable sid-one); e=$(cat "$work/wgerr"); w=$(wg write_record sid-one); e=$e$(cat "$work/wgerr"); h=$(wg has_record sid-one); e=$e$(cat "$work/wgerr")
  if [ "$u" = False ] && [ "$w" = False ] && [ "$h" = False ] && [ ! -e "$(rec sid-one)" ] && [ -z "$e" ]; then pass "unusable store: $1"
  else fail "unusable store: $1 (writable=$u write=$w has=$h err=$e)"; fi
}
for m in 750 705 770 777; do
  reset_store; mkdir -p "$STORE"; chmod "$m" "$STORE"; unusable "existing folder with mode $m"
done
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; printf '1\n' > "$(rec sid-one)"; chmod 755 "$STORE"
[ "$(wg has_record sid-one)" = False ] && pass "unusable store: a record in a 755 folder does not count" || fail "record in wide folder counts"
reset_store; mkdir -p "$HOME/.config/ordo" "$work/elsewhere"; chmod 700 "$work/elsewhere"; ln -s "$work/elsewhere" "$STORE"
unusable "the store folder is a symlink"
[ -z "$(ls -A "$work/elsewhere")" ] && pass "symlinked store folder: its target is left empty" || fail "symlink followed: $(ls -A "$work/elsewhere")"
reset_store; mkdir -p "$HOME/.config" "$work/elsewhere2"; ln -s "$work/elsewhere2" "$HOME/.config/ordo"
unusable "a parent folder (~/.config/ordo) is a symlink"
[ -z "$(ls -A "$work/elsewhere2")" ] && pass "symlinked parent: nothing created under its target" || fail "parent symlink followed: $(ls -A "$work/elsewhere2")"
# a symlinked ~/.config is followed, as usage_log.py and usage_capture.py do (dotfile setups); the folders below it are not
reset_store; mkdir -p "$work/elsewhere3"; ln -s "$work/elsewhere3" "$HOME/.config"
r=$(wg write_record sid-one); e=$(cat "$work/wgerr")
if [ "$r" = True ] && [ "$(wg record_writable sid-one)" = True ] && [ "$(wg has_record sid-one)" = True ] && [ -f "$work/elsewhere3/ordo/workflow-gate/$(code sid-one)" ] \
   && [ "$(mode_of "$work/elsewhere3/ordo")" = 700 ] && [ "$(mode_of "$work/elsewhere3/ordo/workflow-gate")" = 700 ] && [ -z "$e" ]; then
  pass "a symlinked HOME/.config is followed: the store is made 700 under its target and is usable"
else fail "symlinked HOME/.config (write=$r err=$e)"; fi
rm -f "$HOME/.config"; rm -rf "$work/elsewhere3"
mkdir -p "$work/elsewhere4" "$work/real-config"; ln -s "$work/elsewhere4" "$work/real-config/ordo"; ln -s "$work/real-config" "$HOME/.config"
unusable "HOME/.config is a symlink and its ordo folder a symlink too"
[ -z "$(ls -A "$work/elsewhere4")" ] && pass "symlinked ordo under a symlinked HOME/.config: nothing created under its target" || fail "ordo symlink followed"
rm -f "$HOME/.config"
# a missing HOME/.config is made 700, like the sibling hooks make their folders
reset_store; wg write_record sid-one >/dev/null
[ "$(mode_of "$HOME/.config")" = 700 ] && pass "a missing HOME/.config is created 700" || fail "HOME/.config mode $(mode_of "$HOME/.config")"
# another process makes a folder between the check and the mkdir: the mkdir's FileExistsError is not an unusable store
# race <mode>: os.mkdir is patched to make the folder (with that mode) first and then raise FileExistsError, as the loser of the race sees
race() {
  python3 -I -c '
import os, sys
sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1])
import workflow_gate as w
real = os.mkdir
def racing(path, mode=0o777, *, dir_fd=None):
    real(path, int(sys.argv[2], 8), dir_fd=dir_fd)
    raise FileExistsError(17, "File exists", path)
os.mkdir = racing
print(w.write_record("sid-one"), w.record_writable("sid-one"))' "$HOOKS" "$1" 2>"$work/wgerr"
}
reset_store; r=$(race 700)
[ "$r" = "True True" ] && [ -f "$(rec sid-one)" ] && [ ! -s "$work/wgerr" ] && pass "mkdir race (FileExistsError, folders made 700 by the other process): the write succeeds" || fail "mkdir race: [$r] $(cat "$work/wgerr")"
reset_store; r=$(race 755)
[ "$r" = "False False" ] && [ ! -e "$(rec sid-one)" ] && [ ! -s "$work/wgerr" ] && pass "mkdir race with the store folder made 755 by the other process: still unusable (exact-700 check)" || fail "mkdir race 755: [$r] $(cat "$work/wgerr")"
reset_store; mkdir -p "$HOME/.config/ordo"; printf 'x' > "$STORE"; unusable "the store path is a file"
rm -f "$STORE"
if [ "$(id -u)" != 0 ]; then
  reset_store; chmod 500 "$HOME"; unusable "HOME not writable (no folder can be made)"; chmod 700 "$HOME"
  reset_store; mkdir -p "$STORE"; chmod 500 "$STORE"; unusable "store folder not writable (mode 500)"; chmod 700 "$STORE"
else echo "skip - unwritable HOME and folder: running as root"; fi
for h in "" "relative/home"; do
  reset_store
  r=$(cd "$work" && HOME="$h" python3 -I -c 'import sys;sys.dont_write_bytecode=True;sys.path.insert(0,sys.argv[1]);import workflow_gate as w;print(w.record_writable("s"), w.write_record("s"), w.has_record("s"))' "$HOOKS" 2>&1)
  [ "$r" = "False False False" ] && [ ! -e "$work/relative" ] && pass "HOME [$h]: unusable, nothing written" || fail "HOME [$h]: $r"
done
r=$(cd "$work" && env -u HOME python3 -I -c 'import sys;sys.dont_write_bytecode=True;sys.path.insert(0,sys.argv[1]);import workflow_gate as w;print(w.record_writable("s"), w.write_record("s"))' "$HOOKS" 2>&1)
[ "$r" = "False False" ] && pass "HOME unset: unusable" || fail "HOME unset: $r"
reset_store
[ "$(wg write_record "")" = False ] && [ "$(wg has_record "")" = False ] && pass "empty session ID: no record" || fail "empty session ID"
[ ! -e "$STORE" ] || [ -z "$(ls -A "$STORE")" ] && pass "empty session ID: the store holds no file" || fail "empty ID wrote: $(ls -A "$STORE")"

# ---- the write is atomic and follows no symlink: a symlink at the record name is replaced, its target untouched
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; printf 'keep\n' > "$work/target.txt"; ln -s "$work/target.txt" "$(rec sid-one)"
[ "$(wg has_record sid-one)" = False ] && pass "has_record: a symlink at the record name does not count" || fail "symlink record counts"
[ "$(wg write_record sid-one)" = True ] && [ "$(cat "$work/target.txt")" = keep ] && [ -f "$(rec sid-one)" ] && [ ! -L "$(rec sid-one)" ] && [ "$(mode_of "$(rec sid-one)")" = 600 ] \
  && pass "write_record replaces a symlink at the record name by a 600 file; the target is untouched" || fail "symlink at record name (target=$(cat "$work/target.txt"))"
ino1=$(python3 -c 'import os,sys;print(os.stat(sys.argv[1]).st_ino)' "$(rec sid-one)")
[ "$(wg write_record sid-one)" = True ] && ino2=$(python3 -c 'import os,sys;print(os.stat(sys.argv[1]).st_ino)' "$(rec sid-one)")
[ "$ino1" != "${ino2:-}" ] && [ "$(ls -A "$STORE")" = "$(code sid-one)" ] && pass "a second write renames a new file into place (new inode), no temp file left" || fail "rewrite in place (ino $ino1 -> ${ino2:-})"

# ---- the 30-day sweep on each write: old records go; new, foreign, unreadable and odd files stay
ago() { echo $(( $(date +%s) - $1 * 86400 )); }
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"
OLD=0123456789abcdef; NEW=fedcba9876543210; EDGE=00000000000000aa; UNREAD=1111111111111111; JUNK=2222222222222222
printf '%s\n' "$(ago 31)" > "$STORE/$OLD"
printf '%s\n' "$(ago 1)" > "$STORE/$NEW"
printf '%s\n' "$(ago 29)" > "$STORE/$EDGE"
printf '%s\n' "$(ago 40)" > "$STORE/$UNREAD"; chmod 000 "$STORE/$UNREAD"
printf 'not a time\n' > "$STORE/$JUNK"; touch -t 202001010000 "$STORE/$JUNK"
for f in notes.txt AAAAAAAAAAAAAAAA 0123456789abcde 0123456789abcdef0 .tmp-0123456789abcdef-00000000 .tmp-notes .tmp-0123456789ABCDEF-1a2b; do printf '%s\n' "$(ago 90)" > "$STORE/$f"; done
mkdir "$STORE/3333333333333333"
printf '%s\n' "$(ago 90)" > "$work/old-outside"; ln -s "$work/old-outside" "$STORE/4444444444444444"
[ "$(wg write_record sid-one)" = True ] || fail "sweep: write failed"
gone=""; [ -e "$STORE/$OLD" ] || gone=yes
kept=yes
for f in $NEW $EDGE $UNREAD $JUNK notes.txt AAAAAAAAAAAAAAAA 0123456789abcde 0123456789abcdef0 .tmp-0123456789abcdef-00000000 .tmp-notes .tmp-0123456789ABCDEF-1a2b 3333333333333333 4444444444444444 "$(code sid-one)"; do
  [ -e "$STORE/$f" ] || [ -L "$STORE/$f" ] || { kept="no ($f)"; }
done
[ "$gone" = yes ] && pass "sweep: a 16-hex record dated 31 days ago is deleted" || fail "sweep: old record kept"
[ "$kept" = yes ] && [ -f "$work/old-outside" ] && pass "sweep keeps a 1-day and a 29-day record, an unreadable one, one with no time, foreign names, a folder and a symlink (and its target)" || fail "sweep removed: $kept"
chmod 600 "$STORE/$UNREAD"
# stale temp files of a killed write (older than a minute) go on the next write; a fresh one and other names stay
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"
STALE=.tmp-0123456789abcdef-deadbeef; FRESH=.tmp-fedcba9876543210-0badcafe
for f in $STALE $FRESH .tmp-notes .tmp-0123456789abcdef .tmp-0123456789abcdef-xyz; do printf '1\n' > "$STORE/$f"; done
touch -t 202001010000 "$STORE/$STALE" "$STORE/.tmp-notes" "$STORE/.tmp-0123456789abcdef" "$STORE/.tmp-0123456789abcdef-xyz"
wg write_record sid-one >/dev/null
left=$(ls -A "$STORE" | sort | tr '\n' ' ')
want=$(printf '%s\n' $FRESH .tmp-notes .tmp-0123456789abcdef .tmp-0123456789abcdef-xyz "$(code sid-one)" | sort | tr '\n' ' ')
[ "$left" = "$want" ] && pass "sweep removes a stale .tmp-<16hex>-<hex> file; a fresh one and other .tmp names stay" || fail "stale temp sweep: [$left] want [$want]"
# has_record and record_writable delete no record: the sweep runs on a write only
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; printf '%s\n' "$(ago 31)" > "$STORE/$OLD"
wg has_record sid-one >/dev/null; wg record_writable sid-one >/dev/null
[ -e "$STORE/$OLD" ] && pass "sweep runs on a write only (has_record and record_writable delete no old record)" || fail "sweep outside a write"

# ---- reset: SessionStart (every source) and SessionEnd remove this session's record (payload shapes from the T0 probe)
# fire <entry> <payload>: runs the hook (cwd = $proj); sets out, err, rc
fire() {
  out=$(cd "$proj" && { printf '%s' "$2" 2>/dev/null; } | python3 "$gate" "$1" 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}
quiet() { [ "$rc" = 0 ] && [ -z "$out" ] && [ -z "$err" ]; }
start_pl() { jq -nc --arg src "$1" --arg sid "${2-sid-one}" --arg cwd "$proj" '{session_id:$sid,transcript_path:"/synthetic/transcript.jsonl",cwd:$cwd,hook_event_name:"SessionStart",source:$src}'; }
end_pl() { jq -nc --arg sid "${1-sid-one}" --arg cwd "$proj" '{session_id:$sid,transcript_path:"/synthetic/transcript.jsonl",cwd:$cwd,hook_event_name:"SessionEnd",reason:"other"}'; }
reset_store
for src in startup resume compact clear end; do
  wg write_record sid-one >/dev/null; wg write_record sid-two >/dev/null
  if [ "$src" = end ]; then fire reset "$(end_pl sid-one)"; else fire reset "$(start_pl "$src" sid-one)"; fi
  if quiet && [ ! -e "$(rec sid-one)" ] && [ -f "$(rec sid-two)" ]; then pass "reset on ${src/end/SessionEnd}: this session's record removed, another session's kept, silent exit 0"
  else fail "reset on $src (rc=$rc out=[$out] err=[$err] one=$([ -e "$(rec sid-one)" ] && echo kept) two=$([ -e "$(rec sid-two)" ] && echo kept))"; fi
done
fire reset "$(start_pl startup sid-one)"
quiet && pass "reset with no record: silent exit 0" || fail "reset with no record (rc=$rc err=[$err])"
reset_store; fire reset "$(start_pl startup sid-one)"
quiet && [ ! -e "$HOME/.config" ] && pass "reset creates no folder when the store is missing" || fail "reset created $(ls -A "$HOME/.config" 2>/dev/null)"
# a symlink at the record name: the link is removed, its target is not
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; printf 'keep\n' > "$work/target2.txt"; ln -s "$work/target2.txt" "$(rec sid-one)"
fire reset "$(start_pl startup sid-one)"
quiet && [ ! -L "$(rec sid-one)" ] && [ "$(cat "$work/target2.txt")" = keep ] && pass "reset removes a symlink at the record name, never its target" || fail "reset symlink"
reset_store
# an unknown entry point, or none, does nothing
wg write_record sid-one >/dev/null
fire bogus "$(start_pl startup sid-one)"; quiet && [ -f "$(rec sid-one)" ] && pass "unknown entry point: nothing removed, silent" || fail "unknown entry"
out=$(cd "$proj" && printf '%s' "$(start_pl startup sid-one)" | python3 "$gate" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && [ -f "$(rec sid-one)" ] && pass "no entry point: nothing removed, silent" || fail "no entry"

# ---- hooks.json: reset on every SessionStart (no matcher) and on SessionEnd; the earlier entries unchanged
hj="$root/plugins/ordo/hooks/hooks.json"
WG='{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" reset","timeout":5}'
ss=$(jq -c '[.hooks.SessionStart[] | select(.hooks[].command | contains("workflow_gate.py"))]' "$hj")
[ "$ss" = '[{"hooks":['"$WG"']}]' ] && pass "hooks.json: one SessionStart entry with no matcher runs workflow_gate.py reset" || fail "SessionStart workflow_gate entry: $ss"
se=$(jq -c '[.hooks.SessionEnd[] | select(.hooks[].command | contains("workflow_gate.py"))]' "$hj")
[ "$se" = '[{"hooks":['"$WG"']}]' ] && pass "hooks.json: one SessionEnd entry runs workflow_gate.py reset" || fail "SessionEnd workflow_gate entry: $se"
# the hooks.json command, run through sh -c as Claude Code runs it, removes the record
reset_store; wg write_record sid-one >/dev/null
cmd=$(jq -r '.hooks.SessionStart[] | .hooks[] | .command | select(contains("workflow_gate.py"))' "$hj")
out=$(cd "$proj" && printf '%s' "$(start_pl compact sid-one)" | CLAUDE_PLUGIN_ROOT="$root/plugins/ordo" sh -c "$cmd" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && [ ! -e "$(rec sid-one)" ] && pass "the hooks.json command removes the record" || fail "hooks.json command (rc=$rc err=[$err])"

# ---- fail open: bad input or an unusable store gives exit 0, empty stdout, empty stderr, and changes nothing
reset_store; wg write_record sid-one >/dev/null
for bad in '' 'not json {' '[]' '"str"' '5' 'null' '{}' '{"session_id":""}' '{"session_id":5}' '{"session_id":["sid-one"]}' '{"session_id":null}' '{"hook_event_name":"SessionStart","source":"startup"}' $'\xff\xfe'; do
  fire reset "$bad"
  quiet && [ -f "$(rec sid-one)" ] && pass "fail open, stdin [$bad]: silent exit 0, record kept" || fail "fail open [$bad] (rc=$rc out=[$out] err=[$err])"
done
# stdin over 8 MB is not read: nothing removed; just under it is read
reset_store; wg write_record sid-one >/dev/null
python3 -c 'import sys;n=int(sys.argv[1]);s="{\"session_id\":\"sid-one\",\"x\":\"";sys.stdout.write(s+"a"*(n-len(s)-2)+"\"}")' $(( (8 << 20) + 1 )) > "$work/big.json"
out=$(cd "$proj" && python3 "$gate" reset < "$work/big.json" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && [ -f "$(rec sid-one)" ] && pass "stdin of 8 MB + 1 byte: not read, record kept, silent exit 0" || fail "stdin cap (rc=$rc err=[$err] kept=$([ -f "$(rec sid-one)" ] && echo yes))"
python3 -c 'import sys;n=int(sys.argv[1]);s="{\"session_id\":\"sid-one\",\"x\":\"";sys.stdout.write(s+"a"*(n-len(s)-2)+"\"}")' $(( 8 << 20 )) > "$work/big.json"
out=$(cd "$proj" && python3 "$gate" reset < "$work/big.json" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && [ ! -e "$(rec sid-one)" ] && pass "stdin of exactly 8 MB: read, record removed" || fail "stdin at the cap (rc=$rc err=[$err])"
rm -f "$work/big.json"
if [ "$(id -u)" != 0 ]; then
  reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; wg write_record sid-one >/dev/null; chmod 500 "$STORE"
  fire reset "$(start_pl startup sid-one)"
  quiet && pass "fail open: unwritable store folder, reset silent exit 0" || fail "unwritable store (rc=$rc err=[$err])"
  chmod 700 "$STORE"; reset_store; chmod 500 "$HOME"
  fire reset "$(start_pl startup sid-one)"; r=$(wg write_record sid-one)
  quiet && [ "$r" = False ] && [ ! -e "$HOME/.config" ] && pass "fail open: unwritable HOME, reset silent exit 0, write_record False" || fail "unwritable HOME (rc=$rc err=[$err] r=$r)"
  chmod 700 "$HOME"
else echo "skip - unwritable store and HOME: running as root"; fi
out=$(cd "$proj" && printf '%s' "$(start_pl startup sid-one)" | env -u HOME python3 "$gate" reset 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && pass "fail open: HOME unset, silent exit 0" || fail "HOME unset (rc=$rc err=[$err])"

# ---- the switch: `ordo workflow_gate: on|off`, project CLAUDE.md beats ~/.claude/CLAUDE.md, last valid line wins
# off_is <label> <want True|False> [cwd]: gate_is_off(cwd) (default $proj)
off_is() {
  local got
  got=$(cd "$work" && wg gate_is_off "${3-$proj}")  # from $work, so the relative cwd "proj" names the real project
  [ "$got" = "$2" ] && [ ! -s "$work/wgerr" ] && pass "switch: $1 -> off is $2" || fail "switch: $1 (want $2, got [$got] err=$(cat "$work/wgerr"))"
}
sw_files() { rm -f "$proj/CLAUDE.md" "$GLOBAL"; [ -z "$1" ] || printf -- "$1" > "$proj/CLAUDE.md"; [ -z "${2-}" ] || printf -- "$2" > "$GLOBAL"; }
sw_files '' '';                                                     off_is "no line at either level" False
sw_files 'ordo workflow_gate: off\n' '';                            off_is "project off" True
sw_files '' 'ordo workflow_gate: off\n';                            off_is "global off" True
sw_files 'ordo workflow_gate: on\n' 'ordo workflow_gate: off\n';    off_is "project on beats global off" False
sw_files 'ordo workflow_gate: off\n' 'ordo workflow_gate: on\n';    off_is "project off beats global on" True
sw_files 'ordo workflow_gate: off\r\nordo workflow_gate: on\n' '';  off_is "last valid line wins (on last)" False
sw_files '  ordo workflow_gate: off  \r\n' '';                      off_is "padding and CRLF allowed" True
sw_files 'ordo workflow_gate: OFF\n- ordo workflow_gate: off\nordo workflow_gates: off\nordo workflow_gate: no\n' ''; off_is "upper case, bullet, other key, other value ignored" False
sw_files 'ordo workflow_gate: maybe\n' 'ordo workflow_gate: off\n';   off_is "an invalid project line does not hide the global off" True
sw_files 'ordo guard_hook: off\n' 'ordo guard_hook: off\n';        off_is "ordo guard_hook: off at both levels has no effect" False
sw_files 'ordo workflow_gate: off\n' '';                            off_is "relative cwd: the project level is not read" False "proj"
sw_files '' ''
# reset still removes the record when the switch is off, at either level
for lvl in project global; do
  reset_store; wg write_record sid-one >/dev/null
  if [ "$lvl" = project ]; then sw_files 'ordo workflow_gate: off\n' ''; else sw_files '' 'ordo workflow_gate: off\n'; fi
  fire reset "$(start_pl startup sid-one)"
  quiet && [ ! -e "$(rec sid-one)" ] && pass "switch off ($lvl): reset still removes the record" || fail "reset with switch off ($lvl)"
done
sw_files 'ordo guard_hook: off\n' ''
reset_store; wg write_record sid-one >/dev/null; fire reset "$(end_pl sid-one)"
quiet && [ ! -e "$(rec sid-one)" ] && pass "ordo guard_hook: off: reset works as without it" || fail "reset with guard_hook off"
sw_files '' ''

# ---- record: PostToolUse Skill writes the record only for a successful main-session load of ordo:workflow (T0 P1, P5 shapes)
# skill_pl <skill> [session] [success] [agent_id]: a PostToolUse Skill payload; a non-empty agent_id adds agent_id and agent_type
skill_pl() {
  jq -nc --arg s "$1" --arg sid "${2-sid-one}" --argjson ok "${3-true}" --arg aid "${4-}" --arg cwd "$proj" \
    '{hook_event_name:"PostToolUse",session_id:$sid,transcript_path:"/synthetic/transcript.jsonl",cwd:$cwd,tool_name:"Skill",tool_input:{skill:$s},tool_response:{success:$ok,commandName:$s},tool_use_id:"toolu_1"}
     + (if $aid == "" then {} else {agent_id:$aid,agent_type:"ordo:dev"} end)'
}
# records <label> <payload>: the record entry writes the record, silently
records() {
  reset_store; fire record "$2"
  quiet && [ -f "$(rec sid-one)" ] && pass "record: $1 -> record written, silent exit 0" || fail "record: $1 (rc=$rc out=[$out] err=[$err] rec=$([ -f "$(rec sid-one)" ] && echo yes || echo no))"
}
# no_record <label> <payload>: the record entry writes nothing, silently
no_record() {
  reset_store; fire record "$2"
  quiet && [ ! -e "$(rec sid-one)" ] && pass "record: $1 -> no record, silent exit 0" || fail "record: $1 (rc=$rc out=[$out] err=[$err] rec=$([ -e "$(rec sid-one)" ] && echo yes || echo no))"
}
records "a successful main-session load of ordo:workflow" "$(skill_pl ordo:workflow)"
records "agent_id present but empty (main session)" "$(jq -c '. + {agent_id:""}' <<<"$(skill_pl ordo:workflow)")"
no_record "ordo:goal" "$(skill_pl ordo:goal)"
no_record "other:workflow (another plugin's workflow skill)" "$(skill_pl other:workflow)"
no_record "a bare workflow (could be another plugin's skill)" "$(skill_pl workflow)"
no_record "ordo:workflowx" "$(skill_pl ordo:workflowx)"
no_record "success false (a failed or denied load)" "$(skill_pl ordo:workflow sid-one false)"
no_record "success \"true\" as a string" "$(jq -c '.tool_response.success = "true"' <<<"$(skill_pl ordo:workflow)")"
no_record "no tool_response" "$(jq -c 'del(.tool_response)' <<<"$(skill_pl ordo:workflow)")"
no_record "tool_response not an object" "$(jq -c '.tool_response = "ok"' <<<"$(skill_pl ordo:workflow)")"
no_record "a helper's call (agent_id ag-1, agent_type ordo:dev)" "$(skill_pl ordo:workflow sid-one true ag-1)"
no_record "tool_name Bash with a Skill-shaped input" "$(jq -c '.tool_name = "Bash"' <<<"$(skill_pl ordo:workflow)")"
no_record "tool_input not an object" "$(jq -c '.tool_input = "ordo:workflow"' <<<"$(skill_pl ordo:workflow)")"
for lvl in project global; do
  if [ "$lvl" = project ]; then sw_files 'ordo workflow_gate: off\n' ''; else sw_files '' 'ordo workflow_gate: off\n'; fi
  no_record "switch off ($lvl)" "$(skill_pl ordo:workflow)"
done
sw_files 'ordo guard_hook: off\n' ''; records "ordo guard_hook: off has no effect" "$(skill_pl ordo:workflow)"
sw_files '' ''
# AC13: the record does not depend on the usage log: off (default) and on give the same record; usage.jsonl is not touched
for ul in off on; do
  reset_store; mkdir -p "$HOME/.config/ordo"; chmod 700 "$HOME/.config/ordo"
  printf '{"kind":"skill","name":"workflow"}\n' > "$HOME/.config/ordo/usage.jsonl"
  sw_files "ordo usage_log: $ul\n" ''
  fire record "$(skill_pl ordo:workflow)"
  quiet && [ -f "$(rec sid-one)" ] && [ "$(cat "$HOME/.config/ordo/usage.jsonl")" = '{"kind":"skill","name":"workflow"}' ] \
    && pass "AC13 usage_log $ul: the load is recorded, usage.jsonl unchanged" || fail "AC13 usage_log $ul (rc=$rc err=[$err])"
done
sw_files '' ''
# a usage.jsonl that logs a workflow load does not count as a record
reset_store; mkdir -p "$HOME/.config/ordo"; chmod 700 "$HOME/.config/ordo"
printf '{"kind":"skill","name":"workflow","session":"x"}\n' > "$HOME/.config/ordo/usage.jsonl"
[ "$(wg has_record sid-one)" = False ] && pass "AC13 a logged load in usage.jsonl is not a record" || fail "usage.jsonl counted"
# fail open: bad input, an unusable store, a failed guard_bash import: exit 0, empty stdout and stderr, no record
for bad in '' 'not json {' '[]' 'null' '{}' $'\xff\xfe' \
  "$(jq -c 'del(.session_id)' <<<"$(skill_pl ordo:workflow)")" "$(jq -c '.session_id = ""' <<<"$(skill_pl ordo:workflow)")" \
  "$(jq -c '.session_id = 5' <<<"$(skill_pl ordo:workflow)")"; do
  reset_store; fire record "$bad"
  quiet && { [ ! -e "$STORE" ] || [ -z "$(ls -A "$STORE")" ]; } && pass "record fail open, stdin [${bad:0:60}]: silent exit 0, no record" || fail "record fail open [$bad] (rc=$rc out=[$out] err=[$err])"
done
reset_store; mkdir -p "$STORE"; chmod 755 "$STORE"; fire record "$(skill_pl ordo:workflow)"
quiet && [ ! -e "$(rec sid-one)" ] && pass "record fail open: unusable store (mode 755), silent exit 0, no record" || fail "record unusable store (rc=$rc err=[$err])"
# a copy of the hook with no guard_bash.py beside it: the import fails, the hook stays silent and writes nothing
mkdir -p "$work/lonely"; cp "$gate" "$work/lonely/workflow_gate.py"
lonely() { out=$(cd "$proj" && printf '%s' "$2" | python3 "$work/lonely/workflow_gate.py" "$1" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err"); }
reset_store; lonely record "$(skill_pl ordo:workflow)"
quiet && [ ! -e "$(rec sid-one)" ] && pass "record fail open: guard_bash cannot be imported, silent exit 0, no record" || fail "record import failure (rc=$rc out=[$out] err=[$err])"

# ---- remind: UserPromptSubmit prints the SessionStart workflow line until the session has a record (T0 P2, P3, P5)
LINE="ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills)."
prompt_pl() { jq -nc --arg p "$1" --arg sid "${2-sid-one}" --arg cwd "$proj" '{hook_event_name:"UserPromptSubmit",session_id:$sid,transcript_path:"/synthetic/transcript.jsonl",cwd:$cwd,permission_mode:"default",prompt:$p}'; }
# reminds <label>: the last fire printed exactly the line, exit 0, empty stderr
reminds() { [ "$rc" = 0 ] && [ "$out" = "$LINE" ] && [ -z "$err" ] && pass "remind: $1 -> the workflow line" || fail "remind: $1 (rc=$rc out=[$out] err=[$err])"; }
silent() { quiet && pass "remind: $1 -> nothing printed" || fail "remind: $1 (rc=$rc out=[$out] err=[$err])"; }
# the line is goal_context's SessionStart line, word for word (workflow_gate.py may import only guard_bash, so it keeps its own copy)
wl=$(python3 -I -c 'import sys;sys.dont_write_bytecode=True;sys.path.insert(0,sys.argv[1]);import goal_context as g, workflow_gate as w;print(g.WORKFLOW_LINE == w.WORKFLOW_LINE == sys.argv[2])' "$HOOKS" "$LINE" 2>&1)
[ "$wl" = True ] && pass "remind's line equals goal_context.WORKFLOW_LINE" || fail "WORKFLOW_LINE copies differ: $wl"
reset_store
fire remind "$(prompt_pl 'fix the bug')"; reminds "AC1 no record"
fire remind "$(prompt_pl 'fix the bug')"; reminds "AC1 no record, the next message too"
[ ! -e "$HOME/.config" ] && pass "remind without a load writes nothing (no store folder made)" || fail "remind made $(ls -A "$HOME/.config")"
wg write_record sid-one >/dev/null
fire remind "$(prompt_pl 'fix the bug')"; silent "AC2 record present"
fire remind "$(prompt_pl 'fix the bug' sid-two)"; reminds "AC2 another session's record does not count"
# AC9 (record part): a load, then reset (compact), then the reminder prints again
reset_store; fire record "$(skill_pl ordo:workflow)"; fire remind "$(prompt_pl 'go on')"; silent "AC9 after a load"
fire reset "$(start_pl compact sid-one)"; fire remind "$(prompt_pl 'go on')"; reminds "AC9 after the load and a compact reset"
# a typed /ordo:workflow (with or without arguments) writes the record and prints nothing
for p in '/ordo:workflow' '/ordo:workflow fix the bug' $'/ordo:workflow\nfix the bug'; do
  reset_store; fire remind "$(prompt_pl "$p")"
  quiet && [ -f "$(rec sid-one)" ] && pass "remind: typed [${p//$'\n'/\\n}] -> record written, nothing printed" || fail "remind typed [$p] (rc=$rc out=[$out] err=[$err])"
  fire remind "$(prompt_pl 'next')"; silent "the message after a typed [${p//$'\n'/\\n}]"
done
for p in '/ordo:workflowx' '/ordo:goal' '/workflow' ' /ordo:workflow' 'please run /ordo:workflow' 'ordo:workflow' '/other:workflow'; do
  reset_store; fire remind "$(prompt_pl "$p")"
  [ ! -e "$(rec sid-one)" ] && [ "$out" = "$LINE" ] && pass "remind: near miss [$p] -> no record, the line printed" || fail "remind near miss [$p] (out=[$out] rec=$([ -e "$(rec sid-one)" ] && echo yes))"
done
# an injected background notice (T0 P5): never printed on, never recorded from
for p in '<task-notification>done</task-notification>' $'<task-notification>\n/ordo:workflow'; do
  reset_store; fire remind "$(prompt_pl "$p")"
  quiet && [ ! -e "$HOME/.config" ] && pass "remind: task notification [${p//$'\n'/\\n}] -> nothing printed, no record" || fail "remind task notification (rc=$rc out=[$out])"
done
reset_store; fire remind "$(prompt_pl 'see <task-notification>')"; reminds "near miss: <task-notification> not at the start"
# AC11: switch off: no print, no record, at either level
for lvl in project global; do
  if [ "$lvl" = project ]; then sw_files 'ordo workflow_gate: off\n' ''; else sw_files '' 'ordo workflow_gate: off\n'; fi
  reset_store; fire remind "$(prompt_pl 'fix the bug')"; silent "AC11 switch off ($lvl), no record"
  fire remind "$(prompt_pl '/ordo:workflow')"
  quiet && [ ! -e "$HOME/.config" ] && pass "AC11 switch off ($lvl): typed /ordo:workflow writes no record" || fail "AC11 typed with switch off ($lvl)"
done
sw_files 'ordo workflow_gate: on\n' 'ordo workflow_gate: off\n'; reset_store; fire remind "$(prompt_pl 'x')"; reminds "project on beats global off"
sw_files 'ordo guard_hook: off\n' ''; reset_store; fire remind "$(prompt_pl 'x')"; reminds "ordo guard_hook: off has no effect"
sw_files '' ''
# AC13: usage_log off and on give the same reminder and the same typed record
for ul in off on; do
  sw_files "ordo usage_log: $ul\n" ''
  reset_store; fire remind "$(prompt_pl 'x')"; reminds "AC13 usage_log $ul, no record"
  fire remind "$(prompt_pl '/ordo:workflow')"; fire remind "$(prompt_pl 'x')"; silent "AC13 usage_log $ul, after a typed load"
done
sw_files '' ''
# the store is unusable: the reminder still prints (the model should still load the skill)
reset_store; mkdir -p "$STORE"; chmod 755 "$STORE"; fire remind "$(prompt_pl 'x')"; reminds "unusable store (755)"
reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; printf '1\n' > "$(rec sid-one)"; chmod 755 "$STORE"
fire remind "$(prompt_pl 'x')"; reminds "a record in an unusable store does not count"
# a typed /ordo:workflow with an unusable store: the skill loads this turn, so nothing is printed though no record is written
reset_store; mkdir -p "$STORE"; chmod 755 "$STORE"; fire remind "$(prompt_pl '/ordo:workflow')"
quiet && [ -z "$(ls -A "$STORE")" ] && pass "remind: typed /ordo:workflow, unusable store (755) -> nothing printed, nothing written" || fail "remind typed, unusable store (rc=$rc out=[$out] err=[$err])"
reset_store
fire remind "$(jq -c 'del(.session_id)' <<<"$(prompt_pl 'x')")"; reminds "no session_id (no record can exist)"
fire remind "$(jq -c 'del(.prompt)' <<<"$(prompt_pl 'x')")"; reminds "no prompt field"
# fail open: unreadable input or a failed guard_bash import: exit 0, empty stdout and stderr, no record
for bad in '' 'not json {' '[]' 'null' $'\xff\xfe'; do
  reset_store; fire remind "$bad"
  quiet && [ ! -e "$HOME/.config" ] && pass "remind fail open, stdin [$bad]: silent exit 0" || fail "remind fail open [$bad] (rc=$rc out=[$out] err=[$err])"
done
reset_store; lonely remind "$(prompt_pl 'x')"
quiet && pass "remind fail open: guard_bash cannot be imported, silent exit 0" || fail "remind import failure (rc=$rc out=[$out] err=[$err])"
lonely remind "$(prompt_pl '/ordo:workflow')"
quiet && [ ! -e "$HOME/.config" ] && pass "remind fail open: guard_bash cannot be imported, typed load writes no record" || fail "remind import failure typed"

# ---- hooks.json: record on PostToolUse Skill, before the audit entry (which stays last); remind on UserPromptSubmit
wg_cmd() { printf '{"type":"command","command":"python3 \\"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\\" %s","timeout":5}' "$1"; }
pt=$(jq -c '[.hooks.PostToolUse[] | select(any(.hooks[]; .command | contains("workflow_gate.py")))]' "$hj")
[ "$pt" = '[{"matcher":"Skill","hooks":['"$(wg_cmd record)"']}]' ] && pass "hooks.json: one PostToolUse entry, matcher Skill, runs workflow_gate.py record" || fail "PostToolUse workflow_gate entry: $pt"
[ "$(jq -r '.hooks.PostToolUse | last | .hooks[0].command | contains("audit_hook.py")' "$hj")" = true ] && pass "hooks.json: the audit entry stays last in PostToolUse" || fail "PostToolUse order"
up=$(jq -c '.hooks.UserPromptSubmit' "$hj")
[ "$up" = '[{"hooks":['"$(wg_cmd remind)"']}]' ] && pass "hooks.json: one UserPromptSubmit entry runs workflow_gate.py remind" || fail "UserPromptSubmit entry: $up"
# the hooks.json commands, run through sh -c as Claude Code runs them: record writes the record, remind prints the line
hjrun() { out=$(cd "$proj" && printf '%s' "$2" | CLAUDE_PLUGIN_ROOT="$root/plugins/ordo" sh -c "$1" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err"); }
reset_store
hjrun "$(jq -r '.hooks.UserPromptSubmit[0].hooks[0].command' "$hj")" "$(prompt_pl 'x')"; reminds "the hooks.json UserPromptSubmit command, no record"
hjrun "$(jq -r '.hooks.PostToolUse[] | .hooks[] | .command | select(contains("workflow_gate.py"))' "$hj")" "$(skill_pl ordo:workflow)"
quiet && [ -f "$(rec sid-one)" ] && pass "the hooks.json PostToolUse command writes the record" || fail "hooks.json record command (rc=$rc err=[$err])"
hjrun "$(jq -r '.hooks.UserPromptSubmit[0].hooks[0].command' "$hj")" "$(prompt_pl 'x')"; silent "the hooks.json UserPromptSubmit command after the load"

# ---- gate: PreToolUse denies the main session's Edit, Write and `git commit` until the session has a record (T0 P3, P5)
# pre_pl <tool> <tool_input json> [session] [agent_id]: a PreToolUse payload; a non-empty agent_id adds agent_id and agent_type
pre_pl() {
  jq -nc --arg t "$1" --argjson in "$2" --arg sid "${3-sid-one}" --arg aid "${4-}" --arg cwd "$proj" \
    '{hook_event_name:"PreToolUse",session_id:$sid,transcript_path:"/synthetic/transcript.jsonl",cwd:$cwd,permission_mode:"default",tool_name:$t,tool_input:$in,tool_use_id:"toolu_2"}
     + (if $aid == "" then {} else {agent_id:$aid,agent_type:"ordo:dev"} end)'
}
edit_pl() { pre_pl Edit '{"file_path":"/p/a.txt","old_string":"a","new_string":"b"}' "$@"; }
write_pl() { pre_pl Write '{"file_path":"/p/a.txt","content":"x"}' "$@"; }
bash_pl() { pre_pl Bash "$(jq -nc --arg c "$1" '{command:$c,description:"d"}')" "${@:2}"; }
# denies <label>: the last fire printed one PreToolUse deny whose reason names the Skill tool and ordo:workflow; exit 0, empty stderr
denies() {
  local d r
  d=$(jq -r 'select(.hookSpecificOutput.hookEventName == "PreToolUse") | .hookSpecificOutput.permissionDecision' <<<"$out" 2>/dev/null)
  r=$(jq -r '.hookSpecificOutput.permissionDecisionReason' <<<"$out" 2>/dev/null)
  if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$d" = deny ] && [[ "$r" == *"Skill tool"* ]] && [[ "$r" == *"ordo:workflow"* ]]; then pass "gate: $1 -> denied"
  else fail "gate: $1 (rc=$rc out=[$out] err=[$err])"; fi
}
passes() { quiet && pass "gate: $1 -> passes silently" || fail "gate: $1 (rc=$rc out=[$out] err=[$err])"; }
reset_store
fire gate "$(edit_pl)"; denies "AC3 Edit, no record"
fire gate "$(write_pl)"; denies "AC3 Write, no record"
wg write_record sid-one >/dev/null
fire gate "$(edit_pl)"; passes "AC5 Edit, record present"
fire gate "$(write_pl)"; passes "AC5 Write, record present"
fire gate "$(edit_pl sid-two)"; denies "another session's record does not count"
reset_store
# AC6: other tools pass (NotebookEdit is out of scope); the tool name must match exactly
for t in Read Grep Glob Agent Skill NotebookEdit edit write MultiEdit; do
  fire gate "$(pre_pl "$t" '{"file_path":"/p/a.txt"}')"; passes "AC6 $t, no record"
done
fire gate "$(jq -c 'del(.tool_name)' <<<"$(edit_pl)")"; passes "no tool_name"
# AC8: a helper's call passes; an empty agent_id is the main session
fire gate "$(edit_pl sid-one ag-1)"; passes "AC8 a helper's Edit (agent_id ag-1)"
fire gate "$(write_pl sid-one ag-1)"; passes "AC8 a helper's Write (agent_id ag-1)"
fire gate "$(jq -c '. + {agent_id:""}' <<<"$(edit_pl)")"; denies "agent_id present but empty (main session)"
# AC10: the switch off at either level lets the call through; project on beats global off; guard_hook: off has no effect
for lvl in project global; do
  if [ "$lvl" = project ]; then sw_files 'ordo workflow_gate: off\n' ''; else sw_files '' 'ordo workflow_gate: off\n'; fi
  fire gate "$(edit_pl)"; passes "AC10 switch off ($lvl), Edit"
done
sw_files 'ordo workflow_gate: on\n' 'ordo workflow_gate: off\n'; fire gate "$(edit_pl)"; denies "project on beats global off"
sw_files 'ordo guard_hook: off\n' 'ordo guard_hook: off\n'; fire gate "$(edit_pl)"; denies "ordo guard_hook: off at both levels leaves the gate on"
# the switch flipped mid-session: read on each call
sw_files '' ''; fire gate "$(edit_pl)"; denies "mid-session flip: on"
sw_files 'ordo workflow_gate: off\n' ''; fire gate "$(edit_pl)"; passes "mid-session flip: then off"
sw_files '' ''; fire gate "$(edit_pl)"; denies "mid-session flip: on again"
# panel change 2: an unusable store lets every call through (a broken store never leaves a session refused for good)
reset_store; mkdir -p "$STORE"; chmod 755 "$STORE"; fire gate "$(edit_pl)"; passes "unusable store (755), Edit"
reset_store; mkdir -p "$HOME/.config/ordo" "$work/elsewhere5"; chmod 700 "$work/elsewhere5"; ln -s "$work/elsewhere5" "$STORE"
fire gate "$(edit_pl)"; passes "unusable store (symlinked folder), Edit"
if [ "$(id -u)" != 0 ]; then
  reset_store; chmod 500 "$HOME"; fire gate "$(edit_pl)"; passes "unusable store (HOME not writable), Edit"; chmod 700 "$HOME"
else echo "skip - gate with an unwritable HOME: running as root"; fi
reset_store
fire gate "$(edit_pl)"; denies "a missing store is made, then the call denied"
# item 46: before it refuses, the gate tries the write; a record that cannot be written now lets the call through
# nothing_left <label>: the store folder is there and holds no file (no trial file, no record)
nothing_left() { [ -d "$STORE" ] && [ -z "$(ls -A "$STORE")" ] && pass "gate: $1 -> nothing left in the store" || fail "gate: $1, store holds [$(ls -A "$STORE" 2>&1)]"; }
empty_store() { reset_store; mkdir -p "$STORE"; chmod 700 "$STORE"; }
# a folder that takes no new files, stand-in that also works on Linux and as root: a sitecustomize.py that fails every
# file creation made relative to a folder descriptor (only the store's files are made that way)
mkdir -p "$work/nofiles"
cat > "$work/nofiles/sitecustomize.py" <<'EOF'
import errno, os
real_open = os.open
def no_new_files(path, flags, mode=0o777, *, dir_fd=None):
    if dir_fd is not None and flags & os.O_CREAT:
        raise PermissionError(errno.EPERM, "Operation not permitted", path)
    return real_open(path, flags, mode, dir_fd=dir_fd)
os.open = no_new_files
EOF
empty_store; export PYTHONPATH="$work/nofiles"
fire gate "$(edit_pl)"; passes "the store takes no new files (stand-in), Edit"
fire gate "$(write_pl)"; passes "the store takes no new files (stand-in), Write"
fire gate "$(bash_pl 'git commit -m x')"; passes "the store takes no new files (stand-in), git commit"
unset PYTHONPATH
nothing_left "the store takes no new files (stand-in)"
# the same with the real flag, macOS only
if [ "$(uname)" = Darwin ]; then
  empty_store; chflags uchg "$STORE"
  fire gate "$(edit_pl)"; passes "the store folder is immutable (chflags uchg), Edit"
  fire record "$(skill_pl ordo:workflow)"; fire gate "$(edit_pl)"; passes "immutable store folder, Edit after a load that could not be recorded"
  chflags nouchg "$STORE"; nothing_left "immutable store folder"
else echo "skip - immutable store folder (chflags uchg): macOS only"; fi
# a full disk, stand-in: a file size limit of 0, so the trial file is made and the write into it fails (half-way).
# Output goes through pipes only: the limit would hide anything written to a file
# fullgate <payload>: the gate under the limit; sets out (stdout and stderr), err, rc
fullgate() {
  out=$(cd "$proj" && ulimit -f 0 && printf '%s' "$1" | python3 "$gate" gate 2>&1) && rc=0 || rc=$?; err=""
}
empty_store
fullgate "$(edit_pl)"; passes "no data can be written (file size limit 0), Edit"
fullgate "$(bash_pl 'git commit -m x')"; passes "no data can be written (file size limit 0), git commit"
nothing_left "no data can be written"
# a folder at the record's name
empty_store; mkdir "$(rec sid-one)"
fire gate "$(edit_pl)"; passes "a folder at the record's name, Edit"
[ -d "$(rec sid-one)" ] && [ "$(ls -A "$STORE")" = "$(code sid-one)" ] && pass "gate: the folder at the record's name is left alone, no trial file" || fail "gate: store holds [$(ls -A "$STORE")]"
# near misses: a healthy store still denies, and the trial leaves no record that would open the gate
empty_store; mkdir "$(rec sid-two)"; fire gate "$(edit_pl)"; denies "a folder at another session's record name"
empty_store; ln -s "$work/nowhere" "$(rec sid-one)"; fire gate "$(edit_pl)"; denies "a symlink at the record name (a write replaces it)"
[ -L "$(rec sid-one)" ] && [ "$(ls -A "$STORE")" = "$(code sid-one)" ] && [ ! -e "$work/nowhere" ] && pass "gate: the symlink and its target are left alone by the trial" || fail "gate: trial changed the symlink"
empty_store; fire gate "$(edit_pl)"; denies "a healthy store"
nothing_left "after a deny"
fire gate "$(edit_pl)"; denies "a healthy store, the next call too"
# the trial runs only when the gate is about to deny: every other call leaves the store folder untouched
# untouched <label> <payload>: the store folder's modification time (set to the past first) does not move
mtime() { python3 -c 'import os,sys;print(int(os.stat(sys.argv[1]).st_mtime))' "$STORE"; }
untouched() {
  touch -t 202001010000 "$STORE"; local before; before=$(mtime)
  fire gate "$2"; passes "$1"
  [ "$(mtime)" = "$before" ] && pass "gate: $1 -> no trial write" || fail "gate: $1 wrote into the store"
}
untouched "Read, no record" "$(pre_pl Read '{"file_path":"/p/a.txt"}')"
untouched "git status, no record" "$(bash_pl 'git status')"
untouched "a helper's Edit" "$(edit_pl sid-one ag-1)"
sw_files 'ordo workflow_gate: off\n' ''; untouched "switch off, Edit" "$(edit_pl)"; sw_files '' ''
wg write_record sid-one >/dev/null; untouched "Edit with a record" "$(edit_pl)"
# near miss for the check above: a deny does write into the folder (the trial)
empty_store; touch -t 202001010000 "$STORE"; before=$(mtime); fire gate "$(edit_pl)"
[ "$(mtime)" != "$before" ] && pass "gate: a deny tries a write in the store folder" || fail "gate: a deny wrote nothing"
reset_store
# AC4: Bash running `git commit`, through guard_bash's tokenizer and segment walk, is denied; text mentions pass
reset_store
while IFS= read -r c; do
  fire gate "$(bash_pl "$c")"; denies "AC4 [$c]"
done <<'EOF'
git commit -m x
git commit
/usr/bin/git commit --amend --no-edit
git -C d commit -m x
git -c k=v commit -m x
git --git-dir=.git --work-tree . commit -m x
sudo git commit -m x
sudo -u me git commit -m x
env X=1 git commit -m x
X=1 git commit -m x
command git commit -m x
command -p git commit -m x
time nohup git commit -m x
a && git commit -m x
a; git commit -m x
a || git commit -m x
a | git commit -F -
(git commit -m x)
if true; then git commit -m x; fi
bash -c "git commit -m x"
sh -c 'cd d && git commit -m x'
bash -c "bash -c 'git commit -m x'"
echo $(git commit -m x)
echo `git commit -m x`
xargs git commit -m
xargs -n 1 -I {} git commit -m {}
printf x | xargs -0 git commit -F
git log --oneline -1; git commit -m "a git commit message"
EOF
# a heredoc fed to a shell is run, so its body counts
fire gate "$(bash_pl $'bash <<EOF\ngit commit -m x\nEOF')"; denies "AC4 a heredoc fed to bash"
fire gate "$(bash_pl $'git add a\ngit commit -m x')"; denies "AC4 on the second line"
while IFS= read -r c; do
  fire gate "$(bash_pl "$c")"; passes "AC6 [$c]"
done <<'EOF'
git commit-tree HEAD^{tree} -m x
git log --grep commit
git log --grep=commit
git status
git show commit
git -C commit status
echo "git commit"
echo git commit
printf '%s\n' 'git commit -m x'
gh pr create --body "run git commit first"
git tag -a v1 -m "after git commit"
grep -r "git commit" .
# git commit -m x
echo hi # git commit
gitk commit
commit
git
xargs echo git commit
command -v git commit
command -V git
command -p -v git commit
command -p -V git commit
git commit --help
git commit -h
git -C d commit --amend --help
echo x > a.txt
sed -i '' s/a/b/ a.txt
mv a.txt b.txt
cat a.txt >> b.txt
git push origin main
git merge --no-ff main
git commit -m "unclosed
EOF
fire gate "$(bash_pl $'cat <<EOF > msg.txt\ngit commit -m x\nEOF')"; passes "AC6 a heredoc body that is not run"
fire gate "$(bash_pl $'git commit -m "$(cat <<EOF\nfix\nEOF\n)"')"; denies "AC4 a commit whose message comes from a heredoc"
wg write_record sid-one >/dev/null
fire gate "$(bash_pl 'git commit -m x')"; passes "AC5 git commit, record present"
fire gate "$(bash_pl 'git commit -m x' sid-one ag-1)"; passes "AC8 a helper's git commit"
reset_store; fire gate "$(bash_pl 'git commit -m x' sid-one ag-1)"; passes "AC8 a helper's git commit, no record"
sw_files 'ordo workflow_gate: off\n' ''; fire gate "$(bash_pl 'git commit -m x')"; passes "AC10 switch off, git commit"
sw_files 'ordo guard_hook: off\n' ''; fire gate "$(bash_pl 'git commit -m x')"; denies "ordo guard_hook: off leaves the gate on, git commit"
sw_files '' ''
# AC5 and AC9 through the entry points: a load opens the gate; a compact reset closes it; a typed load opens it again
reset_store; fire gate "$(edit_pl)"; denies "before the load"
fire record "$(skill_pl ordo:workflow)"; fire gate "$(edit_pl)"; passes "AC5 after a recorded Skill load"
fire reset "$(start_pl compact sid-one)"; fire gate "$(edit_pl)"; denies "AC9 after a compact reset"
fire remind "$(prompt_pl '/ordo:workflow')"; fire gate "$(write_pl)"; passes "after a typed /ordo:workflow"
fire reset "$(end_pl sid-one)"; fire gate "$(write_pl)"; denies "after a SessionEnd reset"
# AC18: no run exemption: ORDO_PROJECTRUN set or not, the same decision
for m in set empty; do
  reset_store
  if [ $m = set ]; then export ORDO_PROJECTRUN="$work/run"; else export ORDO_PROJECTRUN=""; fi
  fire gate "$(edit_pl)"; denies "AC18 ORDO_PROJECTRUN $m, no record"
  wg write_record sid-one >/dev/null; fire gate "$(edit_pl)"; passes "AC18 ORDO_PROJECTRUN $m, record present"
done
unset ORDO_PROJECTRUN
# AC17 fail open: bad input, no session ID, a failed guard_bash import: exit 0, empty stdout and stderr
reset_store
for bad in '' 'not json {' '[]' 'null' '"str"' '{}' $'\xff\xfe' \
  "$(jq -c 'del(.session_id)' <<<"$(edit_pl)")" "$(jq -c '.session_id = ""' <<<"$(edit_pl)")" "$(jq -c '.session_id = 5' <<<"$(edit_pl)")" \
  "$(jq -c '.tool_input = "x"' <<<"$(bash_pl 'git commit -m x')")" "$(jq -c '.tool_input.command = 5' <<<"$(bash_pl 'git commit -m x')")"; do
  fire gate "$bad"; passes "AC17 fail open, stdin [${bad:0:70}]"
done
reset_store; lonely gate "$(edit_pl)"; passes "AC17 guard_bash cannot be imported, Edit"
lonely gate "$(bash_pl 'git commit -m x')"; passes "AC17 guard_bash cannot be imported, git commit"
out=$(cd "$proj" && printf '%s' "$(edit_pl)" | env -u HOME python3 "$gate" gate 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
passes "AC17 HOME unset"

# ---- hooks.json: the gate runs next to the guard in its PreToolUse entry (panel change 7), the guard command listed first
GUARD='{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/guard_bash.py\"","timeout":10}'
p0=$(jq -c '.hooks.PreToolUse[0]' "$hj")
[ "$p0" = '{"matcher":"Bash|Edit|Write|NotebookEdit","hooks":['"$GUARD"','"$(wg_cmd gate)"']}' ] && pass "hooks.json: PreToolUse[0] runs workflow_gate.py gate next to the guard (guard command listed first)" || fail "PreToolUse[0]: $p0"
[ "$(jq '[.hooks[][] | .hooks[] | select(.command | contains("workflow_gate.py\" gate"))] | length' "$hj")" = 1 ] && pass "hooks.json: the gate is registered once" || fail "gate registration count"
gcmd=$(jq -r '.hooks.PreToolUse[0].hooks[1].command' "$hj")
reset_store; hjrun "$gcmd" "$(edit_pl)"; denies "the hooks.json gate command, Edit, no record"
hjrun "$gcmd" "$(bash_pl 'git -C d commit -m x')"; denies "the hooks.json gate command, git commit, no record"
wg write_record sid-one >/dev/null; hjrun "$gcmd" "$(edit_pl)"; passes "the hooks.json gate command, Edit, record present"

echo
if [ "$fails" -eq 0 ]; then echo "all passed"; else echo "$fails failed"; exit 1; fi
