#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/usage_capture.py. Free: temp HOME per case, no network, no model, never the real ~/.config/ordo.
# Seams: capture (status line JSON on stdin + a temp HOME -> stdout, exit code, ~/.config/ordo/rate-limits.json) and
# read (stored file + args + ORDO_USAGE_NOW clock -> stdout, exit code). Set USAGE_CAPTURE=<path> to test another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
S=${USAGE_CAPTURE:-$root/plugins/ordo/skills/projectrun/usage_capture.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/usage-capture-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null || true
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

n=0
home=; dir=; file=
# newhome: a fresh HOME for one case (sets home, dir, file)
newhome() { n=$((n + 1)); home=$work/h$n; dir=$home/.config/ordo; file=$dir/rate-limits.json; mkdir -p "$home"; }
# capture <stdin-text> [args...]: runs the capture with that stdin; sets rc, out, err
capture() { local in=$1; shift; printf '%s' "$in" | HOME=$home python3 -I "$S" "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
# readit [args...]: runs `read`; sets rc, out, err (ORDO_USAGE_NOW passes through when set)
readit() { HOME=$home python3 -I "$S" read "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
mode() { python3 -c 'import os,stat,sys;print(oct(stat.S_IMODE(os.lstat(sys.argv[1]).st_mode)))' "$1"; }
# stored: the stored file as sorted key=value pairs, captured_at replaced by its shape check
stored() { python3 -I -c '
import json,re,sys
r=json.loads(open(sys.argv[1]).read())
t=r.pop("captured_at")
print("time_ok" if re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ",t) else "time_bad:"+t)
print(" ".join("%s=%r"%(k,r[k]) for k in sorted(r)))' "$1" 2>&1; }

PROBE='{"session_id":"abc","model":{"id":"claude-haiku"},"rate_limits":{"seven_day":{"used_percentage":3,"resets_at":1798167600}}}'

# ---------------------------------------------------------------- capture: the probe shape
newhome; capture "$PROBE"
if [ "$rc" = 0 ] && [ -z "$out" ] && [ "$(stored "$file")" = "time_ok
resets_at=1798167600 used_percentage=3" ]; then ok "probe shape: file holds used_percentage, resets_at and a UTC capture time; exit 0, no stdout"
else bad "probe shape (rc=$rc out=[$out] err=[$err] file=[$(cat "$file" 2>&1)])"; fi
# near misses that are still good: five_hour beside seven_day is ignored, a fractional percentage is kept
newhome; capture '{"rate_limits":{"five_hour":{"used_percentage":55,"resets_at":1798000000},"seven_day":{"used_percentage":12.5,"resets_at":1798167600}}}'
if [ "$rc" = 0 ] && [ -z "$out" ] && [ "$(stored "$file")" = "time_ok
resets_at=1798167600 used_percentage=12.5" ]; then ok "five_hour beside seven_day: only the seven_day figure is stored"
else bad "five_hour beside seven_day (rc=$rc out=[$out] file=[$(cat "$file" 2>&1)])"; fi

# ---------------------------------------------------------------- capture: bad input writes nothing, silently, exit 0
# quiet <label> <stdin>: on a fresh HOME no file and no folder; on a HOME with a good reading, the reading is left as it was
quiet() {
  newhome; capture "$2"
  if [ "$rc" = 0 ] && [ -z "$out" ] && [ -z "$err" ] && [ ! -e "$home/.config" ]; then ok "writes nothing: $1"
  else bad "writes nothing: $1 (rc=$rc out=[$out] err=[$err] config=$([ -e "$home/.config" ] && echo present || echo absent))"; fi
  capture "$PROBE"; local before; before=$(cat "$file" 2>&1)
  capture "$2"
  if [ "$rc" = 0 ] && [ -z "$out" ] && [ "$(cat "$file" 2>&1)" = "$before" ]; then ok "keeps the earlier reading: $1"
  else bad "keeps the earlier reading: $1 (rc=$rc file=[$(cat "$file" 2>&1)] before=[$before])"; fi
}
quiet "no rate_limits (non-subscriber, before the first response)" '{"session_id":"abc","model":{"id":"claude-haiku"}}'
quiet "five_hour only" '{"rate_limits":{"five_hour":{"used_percentage":40,"resets_at":1798000000}}}'
quiet "seven_day without used_percentage" '{"rate_limits":{"seven_day":{"resets_at":1798167600}}}'
quiet "seven_day without resets_at" '{"rate_limits":{"seven_day":{"used_percentage":3}}}'
quiet "malformed JSON" '{"rate_limits":{"seven_day":{"used_percentage":3,'
quiet "empty stdin" ''
quiet "not an object" '[1,2,3]'
quiet "rate_limits null" '{"rate_limits":null}'
quiet "seven_day a number" '{"rate_limits":{"seven_day":3}}'
quiet "percentage a string" '{"rate_limits":{"seven_day":{"used_percentage":"3","resets_at":1798167600}}}'
quiet "percentage true" '{"rate_limits":{"seven_day":{"used_percentage":true,"resets_at":1798167600}}}'
quiet "percentage negative" '{"rate_limits":{"seven_day":{"used_percentage":-1,"resets_at":1798167600}}}'
quiet "percentage NaN" '{"rate_limits":{"seven_day":{"used_percentage":NaN,"resets_at":1798167600}}}'
quiet "resets_at a string" '{"rate_limits":{"seven_day":{"used_percentage":3,"resets_at":"soon"}}}'
quiet "not UTF-8" "$(printf '\xff\xfe{')"

# ---------------------------------------------------------------- capture: modes, symlinks, failures (silent, exit 0)
newhome; capture "$PROBE"
[ "$(mode "$file")" = 0o600 ] && ok "new file is mode 600" || bad "new file mode $(mode "$file")"
[ "$(mode "$dir")" = 0o700 ] && ok "new folder is mode 700" || bad "new folder mode $(mode "$dir")"
newhome; mkdir -p "$dir"; printf 'old\n' > "$file"; chmod 644 "$file"; capture "$PROBE"
[ "$(mode "$file")" = 0o600 ] && grep -q used_percentage "$file" && ok "existing 644 file is replaced by a mode 600 file" || bad "existing file mode $(mode "$file") [$(cat "$file")]"
newhome; capture "$PROBE"; capture "$PROBE"
[ -z "$(find "$dir" -name '*.tmp')" ] && [ "$(ls -A "$dir")" = rate-limits.json ] && ok "no temp file left behind" || bad "temp file left: $(ls -A "$dir")"
# silent <label>: exit 0, nothing on stdout or stderr
silent() { if [ "$rc" = 0 ] && [ -z "$out" ] && [ -z "$err" ]; then ok "silent exit 0: $1"; else bad "silent exit 0: $1 (rc=$rc out=[$out] err=[$err])"; fi; }
newhome; mkdir -p "$dir"; printf 'SECRET\n' > "$work/target$n"; ln -s "$work/target$n" "$file"; capture "$PROBE"; silent "symlinked file"
[ "$(cat "$work/target$n")" = SECRET ] && [ -L "$file" ] && ok "symlinked file: not followed, not replaced" || bad "symlinked file: target=[$(cat "$work/target$n")] link=$([ -L "$file" ] && echo kept || echo gone)"
newhome; mkdir -p "$home/.config" "$work/elsewhere$n"; ln -s "$work/elsewhere$n" "$dir"; capture "$PROBE"; silent "symlinked folder"
[ -z "$(ls -A "$work/elsewhere$n")" ] && ok "symlinked folder: not followed" || bad "symlinked folder written: $(ls -A "$work/elsewhere$n")"
if [ "$(id -u)" != 0 ]; then
  newhome; mkdir -p "$dir"; chmod 500 "$dir"; capture "$PROBE"; silent "unwritable folder"
  chmod 700 "$dir"; [ -z "$(ls -A "$dir")" ] && ok "unwritable folder: nothing written" || bad "unwritable folder has files: $(ls -A "$dir")"
else
  ok "running as root: unwritable folder case skipped"
fi
newhome; mkdir -p "$dir"; mkdir "$file"; capture "$PROBE"; silent "file is a folder"
[ "$(ls -A "$dir")" = rate-limits.json ] && ok "file is a folder: the failed write leaves no temp file" || bad "file is a folder: left $(ls -A "$dir")"
newhome; printf '%s' "$PROBE" | env -u HOME python3 -I "$S" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); silent "no HOME"
mkdir "$work/cwd"
(cd "$work/cwd" && printf '%s' "$PROBE" | HOME=relative/home python3 -I "$S" >"$work/out" 2>"$work/err"); rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); silent "relative HOME"
[ -z "$(ls -A "$work/cwd")" ] && ok "relative HOME: nothing written in the current folder" || bad "relative HOME wrote into the current folder: $(ls -A "$work/cwd")"

# ---------------------------------------------------------------- capture --tee: stdin copied to stdout byte for byte, whatever it holds
# tee <label> <stdin-file>: stdout equals the input bytes, exit 0
teecase() {
  HOME=$home python3 -I "$S" --tee <"$2" >"$work/out" 2>"$work/err"; rc=$?
  if [ "$rc" = 0 ] && cmp -s "$2" "$work/out" && [ ! -s "$work/err" ]; then ok "--tee passes stdin through: $1"
  else bad "--tee passes stdin through: $1 (rc=$rc out=[$(cat "$work/out")] err=[$(cat "$work/err")])"; fi
}
printf '%s\n' "$PROBE" > "$work/in-probe"
printf '{"rate_limits":{"seven_day":' > "$work/in-bad"
printf '\xff\xfe not utf8 \x00 end' > "$work/in-bin"
: > "$work/in-empty"
newhome; teecase "probe shape" "$work/in-probe"
[ "$(stored "$file" | tail -1)" = "resets_at=1798167600 used_percentage=3" ] && ok "--tee also captures" || bad "--tee did not capture ($(cat "$file" 2>&1))"
newhome; teecase "malformed JSON" "$work/in-bad"; [ ! -e "$home/.config" ] && ok "--tee malformed: nothing written" || bad "--tee malformed wrote"
newhome; teecase "binary, not UTF-8" "$work/in-bin"
newhome; teecase "empty stdin" "$work/in-empty"
newhome; mkdir -p "$home/.config" "$work/elsewhere$n"; ln -s "$work/elsewhere$n" "$dir"; teecase "capture fails (symlinked folder)" "$work/in-probe"
# a reader that stops early (closed pipe): still exit 0 and no note
python3 -c 'print("x" * 2000000)' > "$work/in-big"
newhome; HOME=$home python3 -I "$S" --tee <"$work/in-big" 2>"$work/err" | head -c 1 >/dev/null; rc=${PIPESTATUS[0]}
[ "$rc" = 0 ] && [ ! -s "$work/err" ] && ok "--tee into a closed pipe: exit 0, no note" || bad "--tee into a closed pipe (rc=$rc err=[$(cat "$work/err")])"
# a reader that never reads (`true`, `echo x`): the input arrives after the reader has gone, so the write always hits
# a closed pipe; the reading is still saved, exit 0, no note
for reader in true 'echo x'; do
  newhome; { sleep 1; printf '%s' "$PROBE"; } | HOME=$home python3 -I "$S" --tee 2>"$work/err" | $reader >/dev/null; rc=${PIPESTATUS[1]}
  if [ "$rc" = 0 ] && [ ! -s "$work/err" ] && [ "$(stored "$file" | tail -1)" = "resets_at=1798167600 used_percentage=3" ]; then ok "--tee into '$reader': reading saved, exit 0, no note"
  else bad "--tee into '$reader' (rc=$rc err=[$(cat "$work/err")] file=[$(cat "$file" 2>&1)])"; fi
done
newhome; capture "$PROBE" --bogus
if [ "$rc" = 2 ] && [ -z "$out" ] && [ -n "$err" ] && [ ! -e "$home/.config" ]; then ok "unknown argument: exit 2, a note, nothing written"
else bad "unknown argument (rc=$rc out=[$out] err=[$err])"; fi

# ---------------------------------------------------------------- read: prints the stored percentage; missing, malformed or stale exits non-zero
# T = 2026-12-20T10:00:00Z = 1797760800 (2026-12-20 is day 20807 since 1970-01-01: 20807*86400 + 10*3600)
T=1797760800
put() { mkdir -p "$dir"; printf '%s' "$1" > "$file"; }
GOODREC='{"used_percentage":3,"resets_at":1798167600,"captured_at":"2026-12-20T10:00:00Z"}'
# unread <label> [read args...]: exit non-zero, nothing on stdout
unread() { local label=$1; shift; readit "$@"; if [ "$rc" != 0 ] && [ -z "$out" ]; then ok "read refuses: $label"; else bad "read refuses: $label (rc=$rc out=[$out] err=[$err])"; fi; }
newhome; put "$GOODREC"; ORDO_USAGE_NOW=$((T + 60)) readit
[ "$rc" = 0 ] && [ "$out" = 3 ] && ok "read: a fresh reading prints 3" || bad "read fresh (rc=$rc out=[$out] err=[$err])"
newhome; put '{"used_percentage":12.5,"resets_at":1798167600,"captured_at":"2026-12-20T10:00:00Z"}'; ORDO_USAGE_NOW=$T readit
[ "$rc" = 0 ] && [ "$out" = 12.5 ] && ok "read: a fractional reading prints 12.5 (age 0)" || bad "read fractional (rc=$rc out=[$out] err=[$err])"
newhome; capture "$PROBE"; readit
[ "$rc" = 0 ] && [ "$out" = 3 ] && ok "read after a real capture, real clock: prints 3" || bad "read after capture (rc=$rc out=[$out] err=[$err])"
export ORDO_USAGE_NOW=$((T + 60))
newhome; unread "missing file"
newhome; put 'not json'; unread "stored file not JSON"
newhome; put ''; unread "stored file empty"
newhome; put '[3]'; unread "stored file not an object"
newhome; put '{"resets_at":1798167600,"captured_at":"2026-12-20T10:00:00Z"}'; unread "stored file without used_percentage"
newhome; put '{"used_percentage":"3","resets_at":1798167600,"captured_at":"2026-12-20T10:00:00Z"}'; unread "stored percentage a string"
newhome; put '{"used_percentage":3,"resets_at":1798167600}'; unread "stored file without captured_at"
newhome; put '{"used_percentage":3,"resets_at":1798167600,"captured_at":"yesterday"}'; unread "stored captured_at not a UTC time"
newhome; put '{"used_percentage":3,"resets_at":1798167600,"captured_at":1797760800}'; unread "stored captured_at a number"
newhome; put '{"used_percentage":3,"resets_at":1798167600,"captured_at":"2026-12-20T10:02:00Z"}'; unread "captured_at in the future"
newhome; mkdir -p "$dir"; printf '%s' "$GOODREC" > "$work/target$n"; ln -s "$work/target$n" "$file"; unread "stored file is a symlink"
newhome; mkdir -p "$file"; unread "stored file is a folder"
# a FIFO in place of the file: refused at once, never blocks (the read is stopped after 5 s, and that counts as a failure)
newhome; mkdir -p "$dir"; mkfifo "$file"
HOME=$home python3 -I "$S" read >"$work/out" 2>"$work/err" & pid=$!
tries=0; while kill -0 "$pid" 2>/dev/null && [ "$tries" -lt 50 ]; do sleep 0.1; tries=$((tries + 1)); done
if kill -0 "$pid" 2>/dev/null; then kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; bad "read refuses: stored file is a FIFO (still blocked after 5 s)"
else wait "$pid"; rc=$?; out=$(cat "$work/out")
  [ "$rc" != 0 ] && [ -z "$out" ] && ok "read refuses: stored file is a FIFO, without blocking" || bad "read refuses: stored file is a FIFO (rc=$rc out=[$out])"; fi
# age: stale at exactly the limit (stale = unreadable), fresh one second before
newhome; put "$GOODREC"
ORDO_USAGE_NOW=$((T + 30 * 60 - 1)) readit; [ "$rc" = 0 ] && [ "$out" = 3 ] && ok "read: 29m59s old with the default 30 is fresh" || bad "read 29m59s (rc=$rc out=[$out] err=[$err])"
ORDO_USAGE_NOW=$((T + 30 * 60)) unread "exactly 30 minutes old with the default 30 is stale"
ORDO_USAGE_NOW=$((T + 5 * 60 - 1)) readit --max-age-minutes 5; [ "$rc" = 0 ] && [ "$out" = 3 ] && ok "read: 4m59s old with --max-age-minutes 5 is fresh" || bad "read 4m59s (rc=$rc out=[$out] err=[$err])"
ORDO_USAGE_NOW=$((T + 5 * 60)) unread "exactly 5 minutes old with --max-age-minutes 5 is stale" --max-age-minutes 5
ORDO_USAGE_NOW=$((T + 45 * 60)) readit --max-age-minutes 60; [ "$rc" = 0 ] && [ "$out" = 3 ] && ok "read: 45 minutes old with --max-age-minutes 60 is fresh" || bad "read 45m/60 (rc=$rc out=[$out] err=[$err])"
# bad arguments: exit 2
for a in 0 -1 abc 1.5 "" 5x; do
  readit --max-age-minutes "$a"; [ "$rc" = 2 ] && [ -z "$out" ] && ok "read refuses --max-age-minutes '$a' (exit 2)" || bad "read --max-age-minutes '$a' (rc=$rc out=[$out])"
done
readit --max-age-minutes; [ "$rc" = 2 ] && [ -z "$out" ] && ok "read refuses --max-age-minutes without a value (exit 2)" || bad "read --max-age-minutes without a value (rc=$rc)"
readit --bogus; [ "$rc" = 2 ] && [ -z "$out" ] && ok "read refuses an unknown option (exit 2)" || bad "read --bogus (rc=$rc)"
unset ORDO_USAGE_NOW

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
