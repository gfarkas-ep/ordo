#!/bin/bash
# Tests for plugins/ordo/skills/workflow/estimates.py (append). Free: temp HOME per case, no network, no model, never the real ~/.config/ordo.
# Seam: script argv + a temp HOME -> stderr, exit code and the files under that HOME. Set ESTIMATES=<path> to test another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
S=${ESTIMATES:-$root/plugins/ordo/skills/workflow/estimates.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/estimates-test.XXXXXX")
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
newhome() { n=$((n + 1)); home=$work/h$n; dir=$home/.config/ordo; file=$dir/estimates.jsonl; mkdir -p "$home"; }
# mkfile: make the folder and an empty file in it
mkfile() { mkdir -p "$dir"; : > "$file"; }
# run <script> <args...>: sets err, rc
run() { local s=$1; shift; HOME=$home python3 -I "$s" "$@" 2>"$work/err" >"$work/out"; rc=$?; err=$(cat "$work/err"); out=$(cat "$work/out"); }
# ago <days>: UTC time that many days back (a negative value is the future)
ago() { python3 -c 'import sys,time;print(time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime(time.time()-float(sys.argv[1])*86400)))' "$1"; }
# put <days-ago> <marker>: append a valid-shaped line with a marker to the file
put() { printf '{"time":"%s","difficulty":"normal","tier":1,"marker":"%s"}\n' "$(ago "$1")" "$2" >> "$file"; }
has() { grep -qF -- "$1" "$file" 2>/dev/null; }
mode() { python3 -c 'import os,stat,sys;print(oct(stat.S_IMODE(os.stat(sys.argv[1]).st_mode)))' "$1"; }
GOOD=(append hard 1 3 4 600 840 200000 310000)

# ---------------------------------------------------------------- refusals: nothing written, one-line note, value never echoed
refuse() { # refuse <label> <secret-or-empty> <args...>
  local label=$1 secret=$2; shift 2
  newhome; run "$S" "$@"
  local lines; lines=$(printf '%s' "$err" | grep -c '')
  if [ "$rc" != 0 ] && [ ! -e "$home/.config" ] && [ "$lines" = 1 ]; then ok "refused: $label"
  else bad "refused: $label (rc=$rc config=$([ -e "$home/.config" ] && echo present || echo absent) err=[$err])"; fi
  if [ -n "$secret" ]; then case "$err$out" in *"$secret"*) bad "refused: $label echoes the value";; *) ok "refused: $label does not echo the value";; esac; fi
}
refuse "difficulty is a path" "/Users/x" append /Users/x 1 3 4 600 840 200000 310000
refuse "difficulty Hard (case)" "" append Hard 1 3 4 600 840 200000 310000
refuse "difficulty empty" "" append "" 1 3 4 600 840 200000 310000
refuse "difficulty easy" "" append easy 1 3 4 600 840 200000 310000
refuse "tier 7" "" append hard 7 3 4 600 840 200000 310000
refuse "tier 0" "" append hard 0 3 4 600 840 200000 310000
refuse "tier 1.5" "" append hard 1.5 3 4 600 840 200000 310000
refuse "estimated rounds -1" "" append hard 1 -1 4 600 840 200000 310000
refuse "actual rounds 1.5" "" append hard 1 3 1.5 600 840 200000 310000
refuse "rounds text" "SECRETTEXT" append hard 1 SECRETTEXT 4 600 840 200000 310000
refuse "seconds -5" "" append hard 1 3 4 -5 840 200000 310000
refuse "seconds 1e3" "" append hard 1 3 4 600 1e3 200000 310000
refuse "tokens text" "" append hard 1 3 4 600 840 many 310000
refuse "tokens too long" "" append hard 1 3 4 600 840 200000 99999999999999
refuse "arabic-indic digit" "" append hard 1 "٣" 4 600 840 200000 310000
refuse "newline in value" "" append hard 1 $'3\n4' 4 600 840 200000 310000
refuse "two money values (no money columns)" "" append hard 1 3 4 600 840 200000 310000 1.5 2.25
refuse "one extra value" "" append hard 1 3 4 600 840 200000 310000 1.5
refuse "too few arguments" "" append hard 1 3 4 600 840 200000
refuse "no arguments" ""
refuse "unknown command" "" bogus hard 1 3 4 600 840 200000 310000
# 9th value act_work_seconds: digits or the word unknown, never above act_seconds; the note names the field
names() { case "$err" in *"$1"*) ok "refusal note names $1";; *) bad "refusal note does not name $1 (err=[$err])";; esac; }
refuse "ten values, all digits" "" append hard 1 3 4 600 840 200000 310000 600 600
refuse "working time empty" "" append hard 1 3 4 600 840 200000 310000 ""; names act_work_seconds
refuse "working time 13 digits" "" append hard 1 3 4 600 840 200000 310000 1234567890123; names act_work_seconds
refuse "working time mixed text" "WORK12ab" append hard 1 3 4 600 840 200000 310000 WORK12ab; names act_work_seconds
refuse "working time UNKNOWN (case)" "" append hard 1 3 4 600 840 200000 310000 UNKNOWN; names act_work_seconds
refuse "working time above wall time" "" append hard 1 3 4 600 840 200000 310000 841; names act_work_seconds

# ---------------------------------------------------------------- a good line
fields() { python3 -I -c '
import json,re,sys
r=json.loads(open(sys.argv[1]).read())
t=r.pop("time")
print("time_ok" if re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ",t) else "time_bad:"+t)
print(" ".join("%s=%r"%(k,r[k]) for k in sorted(r)))' "$1"; }
newhome; run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$(grep -c '' "$file")" = 1 ] && [ "$(fields "$file")" = "time_ok
act_rounds=4 act_seconds=840 act_tokens=310000 difficulty='hard' est_rounds=3 est_seconds=600 est_tokens=200000 tier=1" ]; then ok "good line: one JSON line with the right fields and a UTC time, no money"
else bad "good line (rc=$rc err=[$err] file=[$(cat "$file" 2>/dev/null)])"; fi
run "$S" append normal 2 1 1 0 0 0 0
[ "$(grep -c '' "$file")" = 2 ] && [ "$(tail -1 "$file" | grep -c '"difficulty":"normal"')" = 1 ] && ok "a second append adds a second line, keeps the first" || bad "second append ($(cat "$file"))"
# 9th value: working time as an int, or the string "unknown"; equal to wall time is allowed
for w in 840:840 600:600 unknown:"'unknown'"; do
  newhome; run "$S" "${GOOD[@]}" "${w%%:*}"
  if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$(fields "$file")" = "time_ok
act_rounds=4 act_seconds=840 act_tokens=310000 act_work_seconds=${w#*:} difficulty='hard' est_rounds=3 est_seconds=600 est_tokens=200000 tier=1" ]; then ok "working time ${w%%:*}: stored as act_work_seconds=${w#*:}"
  else bad "working time ${w%%:*} (rc=$rc err=[$err] file=[$(cat "$file" 2>/dev/null)])"; fi
done
# an older 8-field line (no working time) survives the prune and rewrite of a 9-value append
newhome; mkfile; printf '{"difficulty":"normal","tier":1,"est_rounds":1,"act_rounds":2,"est_seconds":60,"act_seconds":90,"est_tokens":5,"act_tokens":6,"time":"%s"}\n' "$(ago 1)" >> "$file"
old=$(cat "$file"); run "$S" "${GOOD[@]}" 700
if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$(grep -c '' "$file")" = 2 ] && [ "$(head -1 "$file")" = "$old" ] && [ "$(tail -1 "$file" | grep -c '"act_work_seconds":700')" = 1 ]; then ok "older 8-field line kept as it was beside a 9-value line"
else bad "older 8-field line (rc=$rc err=[$err] file=[$(cat "$file" 2>/dev/null)])"; fi
# an older line holding money fields: kept as it was, the new line holds no money
newhome; mkfile; printf '{"time":"%s","difficulty":"normal","tier":1,"est_money":1.5,"act_money":2.25,"marker":"oldmoney"}\n' "$(ago 1)" >> "$file"
run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$(grep -c '' "$file")" = 2 ] && has '"act_money":2.25,"marker":"oldmoney"' && [ "$(tail -1 "$file" | grep -c money)" = 0 ]; then ok "older line with money fields: kept, no crash, new line without money"
else bad "older line with money fields (rc=$rc err=[$err] file=[$(cat "$file" 2>/dev/null)])"; fi

# ---------------------------------------------------------------- mode 600, no symlink
newhome; run "$S" "${GOOD[@]}"
[ "$(mode "$file")" = 0o600 ] && ok "new file is mode 600" || bad "new file mode $(mode "$file")"
newhome; mkfile; put 1 keep; chmod 644 "$file"; run "$S" "${GOOD[@]}"
[ "$(mode "$file")" = 0o600 ] && has '"marker":"keep"' && ok "existing 644 file ends mode 600, old line kept" || bad "existing file mode $(mode "$file")"
newhome; mkdir -p "$dir"; printf 'SECRET\n' > "$work/target"; ln -s "$work/target" "$file"; run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && [ -n "$err" ] && [ "$(cat "$work/target")" = SECRET ] && [ -L "$file" ]; then ok "symlinked file: not followed, not replaced, note, exit 0"; else bad "symlinked file (rc=$rc err=[$err] target=[$(cat "$work/target")])"; fi
newhome; mkdir -p "$home/.config"; mkdir "$work/elsewhere$n"; ln -s "$work/elsewhere$n" "$dir"; run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && [ -n "$err" ] && [ -z "$(ls "$work/elsewhere$n")" ]; then ok "symlinked folder: not followed, note, exit 0"; else bad "symlinked folder (rc=$rc err=[$err] ls=[$(ls "$work/elsewhere$n")])"; fi
newhome; run "$S" "${GOOD[@]}"
[ "$(mode "$dir")" = 0o700 ] && ok "new folder is mode 700" || bad "new folder mode $(mode "$dir")"
newhome; run "$S" "${GOOD[@]}"; run "$S" "${GOOD[@]}"
[ -z "$(find "$dir" -name '.*tmp*' -o -name '*.tmp')" ] && ok "no temp file left behind" || bad "temp file left: $(ls -a "$dir")"

# ---------------------------------------------------------------- prune: 90 days
# boundary <script>: 0 when 91 and 90d+1h lines are dropped, 90d-1h and 89 kept
boundary() {
  newhome; mkfile
  put 91 d91; put 90.05 d90p; put 89.95 k90m; put 89 k89
  run "$1" "${GOOD[@]}"
  [ "$rc" = 0 ] && ! has d91 && ! has d90p && has k90m && has k89
}
if boundary "$S"; then ok "prune: 91-day and 90d+1h lines dropped, 90d-1h and 89-day lines kept"; else bad "prune boundary ($(cat "$file"))"; fi
for m in 91 89; do
  # the days constant lives in usage_log.py: shift its use here, and point the copy at the real hooks folder
  sed -e "s/time.time() - KEEP_DAYS \* 86400/time.time() - $m * 86400/" -e "s|^HOOKS = .*|HOOKS = \"$root/plugins/ordo/hooks\"|" "$S" > "$work/mut$m.py"
  if ! grep -q "time.time() - $m \* 86400" "$work/mut$m.py"; then bad "mutation $m: cutoff line not found in the script"
  elif boundary "$work/mut$m.py"; then bad "mutation of the 90-day boundary to $m stays green"; else ok "mutation of the 90-day boundary to $m turns the boundary test red"; fi
done
newhome; mkfile
printf 'not json at all\n[1,2]\n"str"\n{"x":1}\n{"time":"garbage","m":"badtime"}\n{"time":5,"m":"numtime"}\n' >> "$file"
printf '{"time":"%s","m":"future"}\n' "$(ago -3)" >> "$file"
put 200 old200
printf 'carriage\rreturn line\n' >> "$file"
printf '{"time":"%s","m":"oldunterminated"}' "$(ago 200)" >> "$file"
run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && has 'not json at all' && has $'carriage\rreturn line' && has '[1,2]' && has '"str"' && has '{"x":1}' && has badtime && has numtime && has future && has oldunterminated && ! has old200; then ok "prune keeps invalid JSON, non-object, timeless, bad-time and future lines; drops a complete old line"
else bad "prune keep rules (rc=$rc err=[$err] file=[$(cat "$file")])"; fi
[ "$(grep -c '' "$file")" = 10 ] && ok "a last line without newline is kept apart from the new line" || bad "line count $(grep -c '' "$file"): $(cat "$file")"

# ---------------------------------------------------------------- fail open: exit 0 and a one-line note, never a traceback
failopen() { # failopen <label>: checks rc, one-line note without Traceback
  local lines; lines=$(printf '%s' "$err" | grep -c '')
  if [ "$rc" = 0 ] && [ "$lines" = 1 ] && ! printf '%s' "$err" | grep -q Traceback; then ok "fail open: $1"; else bad "fail open: $1 (rc=$rc err=[$err])"; fi
}
if [ "$(id -u)" != 0 ]; then
  newhome; mkdir -p "$dir"; chmod 500 "$dir"; run "$S" "${GOOD[@]}"; failopen "unwritable folder"
  [ -z "$(ls -A "$dir")" ] && ok "unwritable folder: nothing written" || bad "unwritable folder has files"
  chmod 700 "$dir"
  newhome; mkfile; put 1 keep; chmod 000 "$file"; run "$S" "${GOOD[@]}"; failopen "unreadable file"
  chmod 600 "$file"; [ "$(grep -c '' "$file")" = 1 ] && has keep && ok "unreadable file: left as it was" || bad "unreadable file changed"
  newhome; mkdir -p "$home/.config"; chmod 500 "$home/.config"; run "$S" "${GOOD[@]}"; failopen "folder cannot be created"
  chmod 700 "$home/.config"
else
  ok "running as root: permission cases skipped"
fi
newhome; mkdir -p "$dir"; mkdir "$file"; run "$S" "${GOOD[@]}"; failopen "file is a folder"
newhome; mkdir -p "$dir"; head -c 3000 /dev/urandom > "$file"; run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$(grep -c '"difficulty":"hard"' "$file")" = 1 ]; then ok "corrupt (binary) file: exit 0, new line appended, garbage kept"; else bad "corrupt file (rc=$rc err=[$err])"; fi
newhome; mkdir -p "$dir"; printf '\xff\xfe\x00 not utf8\n{"time":"2020-01-01T00:00:00Z","m":"ancient"}\n' > "$file"; run "$S" "${GOOD[@]}"
if [ "$rc" = 0 ] && has 'not utf8' && ! has ancient && has '"difficulty":"hard"'; then ok "corrupt (non-UTF-8) file: exit 0, garbage kept, old line dropped, new line added"; else bad "non-UTF-8 file (rc=$rc err=[$err])"; fi
# the usage hook's code cannot be imported: append fails open, a refusal still exits 2
sed "s|^HOOKS = .*|HOOKS = \"$work/no-such-hooks\"|" "$S" > "$work/noimport.py"
newhome; run "$work/noimport.py" "${GOOD[@]}"; failopen "usage_log cannot be imported"
[ ! -e "$file" ] && ok "failed import: nothing written" || bad "failed import wrote the file"
newhome; run "$work/noimport.py" append bogus 1 3 4 600 840 200000 310000
[ "$rc" = 2 ] && [ ! -e "$home/.config" ] && ok "failed import: a refusal still exits 2" || bad "refusal with failed import (rc=$rc)"

# ---------------------------------------------------------------- concurrent appends keep every line (folder lock)
# concurrent <script>: 0 when 30 appends started at once all end up in the file
concurrent() {
  newhome; mkdir -p "$dir"
  local i
  for i in $(seq 1 30); do HOME=$home python3 -I "$1" append hard 1 "$i" 4 600 840 200000 310000 2>/dev/null & done
  wait
  [ "$(grep -c '"difficulty":"hard"' "$file")" = 30 ]
}
if concurrent "$S"; then ok "30 appends started at once: all 30 lines present"; else bad "concurrent appends kept $(grep -c '' "$file") of 30"; fi
sed -e 's/if not lock(dirfd):/if False:/' -e "s|^HOOKS = .*|HOOKS = \"$root/plugins/ordo/hooks\"|" "$S" > "$work/nolock.py"
if ! grep -q 'if False:' "$work/nolock.py"; then bad "lock mutation: lock line not found in the script"
elif concurrent "$work/nolock.py"; then bad "concurrent test stays green with the lock removed"; else ok "concurrent test turns red with the lock removed"; fi
newhome; HOME="" python3 -I "$S" "${GOOD[@]}" 2>"$work/err" >/dev/null; rc=$?; err=$(cat "$work/err"); failopen "no HOME"

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
