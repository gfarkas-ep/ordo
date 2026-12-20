#!/bin/bash
# Tests for plugins/ordo/hooks/settings_check.py (SessionStart: one notice line per invalid value-setting line). Free:
# fixture dirs + stdin only, no network, no Claude run.
# Seam: hook stdin + project CLAUDE.md + $HOME/.claude/CLAUDE.md -> stdout (one JSON object or nothing), exit code, stderr.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
hook=${HOOK:-$root/plugins/ordo/hooks/settings_check.py}  # HOOK=<path> tests another script (red checks)
tmp_root=${TMPDIR:-/tmp}; tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/settings-hook-test.XXXXXX")
trap '[ -n "${work:-}" ] && [ "${work#"$tmp_root"/}" != "$work" ] && rm -rf "$work"' EXIT

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }

# fake home: the real ~/.claude/CLAUDE.md must never affect a sample
export HOME="$work/home"
mkdir -p "$HOME/.claude"
GLOBAL="$HOME/.claude/CLAUDE.md"

pass=0; fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL - $1"; }

n=0
# proj <content>: a fresh project dir holding CLAUDE.md with the content (printf format); prints its path
proj() { n=$((n + 1)); mkdir -p "$work/p$n"; printf -- "$1" > "$work/p$n/CLAUDE.md"; printf '%s' "$work/p$n"; }
# glob <content>: the global CLAUDE.md holds the content; glob_none: no global CLAUDE.md
glob() { printf "$1" > "$GLOBAL"; }
glob_none() { rm -rf "$GLOBAL"; }
# run <dir> [stdin]: runs the hook with cwd=<dir> and stdin {"cwd": <dir>} (or the given stdin); sets out, err, rc
run() {
  local stdin; stdin=${2-$(jq -nc --arg c "$1" '{cwd: $c}')}
  out=$(cd "$1" && printf '%s' "$stdin" | python3 "$hook" 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}
# notice <name> <dir> <expected lines>: the hook prints one JSON object whose systemMessage and additionalContext are the lines
notice() {
  run "$2"
  local sm ac ev
  sm=$(jq -r '.systemMessage' <<<"$out" 2>/dev/null); ac=$(jq -r '.hookSpecificOutput.additionalContext' <<<"$out" 2>/dev/null)
  ev=$(jq -r '.hookSpecificOutput.hookEventName' <<<"$out" 2>/dev/null)
  if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$sm" = "$3" ] && [ "$ac" = "$3" ] && [ "$ev" = SessionStart ] \
     && [ "$(jq -s length <<<"$out" 2>/dev/null)" = 1 ]; then ok; else
    bad "$1 (rc=$rc err=[$err])"; printf '  want: [%s]\n  got:  [%s]\n' "$3" "$out"
  fi
}
# silent <name> <dir> [stdin]: exit 0, nothing on stdout or stderr
silent() {
  run "$2" "${3-$(jq -nc --arg c "$2" '{cwd: $c}')}"
  [ "$rc" = 0 ] && [ -z "$err" ] && [ -z "$out" ] && ok || bad "$1 (rc=$rc err=[$err] out=[$out])"
}

glob_none
notice "invalid positive integer in the project file: default used" "$(proj 'ordo watch_check_minutes: 4.5\n')" \
  'ordo: ignored "ordo watch_check_minutes: 4.5" in the project CLAUDE.md; using 5 (default)'
for v in 0 +5 0x10 '5 min' 1234567890123456789 ''; do
  notice "positive integer '$v' is invalid" "$(proj "ordo long_run_seconds: $v\n")" \
    "ordo: ignored \"$(printf 'ordo long_run_seconds: %s' "$v" | sed 's/ *$//')\" in the project CLAUDE.md; using 60 (default)"
done
for v in 0 4.5 '30 min'; do
  notice "spike_minutes '$v' is invalid (AC23)" "$(proj "ordo spike_minutes: $v\n")" \
    "ordo: ignored \"ordo spike_minutes: $v\" in the project CLAUDE.md; using 30 (default)"
done
silent "near miss: spike_minutes 45 is valid (AC23)" "$(proj 'ordo spike_minutes: 45\n')"
glob 'ordo max_parallel: 7\n'
notice "invalid project line, valid global line: the global value and level" "$(proj '  ordo max_parallel: 2.5\r\n')" \
  'ordo: ignored "ordo max_parallel: 2.5" in the project CLAUDE.md; using 7 (global)'
glob 'ordo long_run_seconds: 4.5\n'
notice "invalid global line: default used" "$(proj 'no setting here\n')" \
  'ordo: ignored "ordo long_run_seconds: 4.5" in the global CLAUDE.md; using 60 (default)'
notice "invalid global line, valid project line: the project value" "$(proj 'ordo long_run_seconds: 90\n')" \
  'ordo: ignored "ordo long_run_seconds: 4.5" in the global CLAUDE.md; using 90 (project)'
glob_none
notice "invalid line before a valid one in the same file: the valid one is used" "$(proj 'ordo max_parallel: x\nordo max_parallel: 4\n')" \
  'ordo: ignored "ordo max_parallel: x" in the project CLAUDE.md; using 4 (project)'
notice "invalid project_type in the project file" "$(proj 'ordo project_type: long-lived\n')" \
  'ordo: ignored "ordo project_type: long-lived" in the project CLAUDE.md; using none (default)'
cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu)
notice "max_parallel_tests falls back to the CPU core count" "$(proj 'ordo max_parallel_tests: four\n')" \
  "ordo: ignored \"ordo max_parallel_tests: four\" in the project CLAUDE.md; using $cores (default)"
glob 'ordo reader_cap_files: 0\n'
notice "two invalid lines: project first, then global, one line each" "$(proj 'ordo addon_max_lines: 40 lines\nordo long_run_seconds: -1\n')" \
  'ordo: ignored "ordo addon_max_lines: 40 lines" in the project CLAUDE.md; using 40 (default)
ordo: ignored "ordo long_run_seconds: -1" in the project CLAUDE.md; using 60 (default)
ordo: ignored "ordo reader_cap_files: 0" in the global CLAUDE.md; using 10 (default)'
glob_none

# removed settings (item 32 AC11): each removed key still present is named once per level in one line, whatever its value
RM='ordo: removed settings, delete these lines:'
glob 'ordo watch_report_minutes: 10\n'
notice "removed key in the global file only" "$(proj 'no setting here\n')" "$RM watch_report_minutes (global)"
glob_none
notice "removed key in the project file only" "$(proj 'ordo watch_check_by: model\n')" "$RM watch_check_by (project)"
glob 'ordo watch_check_by: model\nordo watch_check_by: script\n'
notice "removed keys at both levels: project first, each key once per level" "$(proj 'ordo watch_check_by: script\nordo watch_report_minutes: 10\n')" \
  "$RM watch_report_minutes (project), watch_check_by (project), watch_check_by (global)"
glob_none
notice "an invalid value of a removed key: named as removed, not reported as ignored" "$(proj 'ordo watch_report_minutes: -1\nordo watch_check_by:\n')" \
  "$RM watch_report_minutes (project), watch_check_by (project)"
notice "a removed key next to valid and invalid kept keys in the same file" "$(proj 'ordo watch_check_minutes: 7\nordo watch_check_by: model\nordo max_parallel: x\nordo long_run_seconds: 90\n')" \
  "ordo: ignored \"ordo max_parallel: x\" in the project CLAUDE.md; using 3 (default)
$RM watch_check_by (project)"
glob 'ordo watch_check_minutes: 9\n'
silent "near miss: the kept watch_check_minutes raises no notice at either level" "$(proj 'ordo watch_check_minutes: 7\n')"
glob_none
silent "near miss: a bullet, an upper-case key or a longer key is not a removed-setting line" "$(proj '- ordo watch_check_by: model\nordo Watch_check_by: model\nordo watch_check_by_x: 1\nordo watch_report_minutes_old: 10\n')"

# the accepted value keys are the keys accepted before item 32 minus the two removed ones. BEFORE is the KEYS list of
# settings_check.py at commit b447af4; where that commit is in the history, it is also read from there and compared.
BEFORE="watch_check_minutes watch_report_minutes long_run_seconds max_parallel max_parallel_tests reader_threshold_tokens reader_threshold_files reader_cap_tokens reader_cap_files addon_max_lines spike_minutes watch_check_by addon_scope project_type domain_skills"
REMOVED="watch_report_minutes watch_check_by"
if git -C "$root" cat-file -e b447af4:plugins/ordo/hooks/settings_check.py 2>/dev/null; then
  mkdir -p "$work/base"; git -C "$root" show b447af4:plugins/ordo/hooks/settings_check.py > "$work/base/settings_check.py"
  base=$(cd "$work/base" && python3 -c 'import sys; sys.dont_write_bytecode = True; import settings_check; print(" ".join(settings_check.KEYS))')
  [ "$base" = "$BEFORE" ] && ok || bad "BEFORE differs from the KEYS of b447af4: [$base]"
fi
for k in $BEFORE; do
  run "$(proj "ordo $k: bad value\n")"; sm=$(jq -r '.systemMessage' <<<"$out" 2>/dev/null)
  case " $REMOVED " in
    *" $k "*) [ "$sm" = "$RM $k (project)" ] && ok || bad "removed key $k: [$sm]";;
    *) case "$sm" in "ordo: ignored \"ordo $k: bad value\" in the project CLAUDE.md; using "*) ok;; *) bad "kept key $k is no longer checked: [$sm]";; esac;;
  esac
done
want_keys=
for k in $BEFORE; do case " $REMOVED " in *" $k "*) ;; *) want_keys="$want_keys$k ";; esac; done
got_keys=$(cd "$(dirname "$hook")" && python3 -c 'import sys; sys.dont_write_bytecode = True; import settings_check; print(" ".join(settings_check.KEYS), end=" ")')
[ "$got_keys" = "$want_keys" ] && ok || bad "KEYS: want [$want_keys] got [$got_keys]"
glob_none
notice "invalid addon_scope: default used" "$(proj 'ordo addon_scope: everywhere\n')" \
  'ordo: ignored "ordo addon_scope: everywhere" in the project CLAUDE.md; using global (default)'
notice "domain_skills name with a space" "$(proj 'ordo domain_skills: a b\n')" \
  'ordo: ignored "ordo domain_skills: a b" in the project CLAUDE.md; using none (default)'
notice "domain_skills empty name" "$(proj 'ordo domain_skills: a,,b\n')" \
  'ordo: ignored "ordo domain_skills: a,,b" in the project CLAUDE.md; using none (default)'
notice "domain_skills empty list" "$(proj 'ordo domain_skills: \n')" \
  'ordo: ignored "ordo domain_skills:" in the project CLAUDE.md; using none (default)'
glob 'ordo domain_skills: acme:pci-rules, error-messages\n'
notice "invalid project domain_skills, valid global list: the global list and level" "$(proj 'ordo domain_skills: a, b c\n')" \
  'ordo: ignored "ordo domain_skills: a, b c" in the project CLAUDE.md; using acme:pci-rules, error-messages (global)'
glob_none

# no notice
silent "valid lines of every checked kind" "$(proj 'ordo watch_check_minutes: 7\nordo max_parallel_tests: 007\nordo project_type: prototype\nordo reader_threshold_tokens: 999999999999999999\nordo addon_scope: ask\nordo domain_skills: acme:pci-rules, error-messages\n')"
silent "free-text keys are never reported" "$(proj 'ordo project_type_goal: anything\nordo some_future_key: 4.5\n')"
silent "a leftover token_price line is an unknown key: never reported" "$(proj 'ordo token_price_sonnet: abc\nordo token_price_opus: $15\n')"
silent "prose, bullets, upper case and switch lines are not setting lines" "$(proj '- ordo max_parallel: 2.5\nset ordo max_parallel: 2.5\nordo Max_parallel: 2.5\nordo qa_check: maybe\n')"
glob 'ordo project_type: weird\n'
silent "project_type in the global file is ignored, never reported" "$(proj '')"
glob_none
silent "no CLAUDE.md anywhere" "$(mkdir -p "$work/empty" && printf '%s' "$work/empty")"

# fail open and silent
silent "non-UTF-8 project file" "$(proj 'ordo max_parallel: 2.5\n\xff\xfe\n')"
d="$work/isdir"; mkdir -p "$d/CLAUDE.md"
silent "CLAUDE.md is a directory" "$d"
d=$(proj 'ordo max_parallel: 2.5\n'); chmod 000 "$d/CLAUDE.md"
silent "unreadable project file" "$d"
chmod 600 "$d/CLAUDE.md"
d=$(proj 'ordo max_parallel: 2.5\n')
run "$d" 'not json {'
[ "$rc" = 0 ] && [ -z "$err" ] && [ "$(jq -r .systemMessage <<<"$out")" = 'ordo: ignored "ordo max_parallel: 2.5" in the project CLAUDE.md; using 3 (default)' ] && ok || bad "malformed stdin (rc=$rc err=[$err] out=[$out])"
silent "stdin cwd that does not exist" "$d" '{"cwd": "/nonexistent/ordo-settings-test"}'
out=$(cd "$d" && printf '{"cwd": "%s"}' "$d" | HOME='' python3 "$hook" 2>"$work/err") && rc=0 || rc=$?
[ "$rc" = 0 ] && [ ! -s "$work/err" ] && [ "$(jq -r .systemMessage <<<"$out")" = 'ordo: ignored "ordo max_parallel: 2.5" in the project CLAUDE.md; using 3 (default)' ] && ok || bad "HOME empty: project file still read (rc=$rc out=[$out])"
d=$(proj 'ordo max_parallel: 2.5\n'); head -c 1100000 /dev/zero | tr '\0' x >> "$d/CLAUDE.md"
silent "project file over 1 MB is silent" "$d"

# the hooks.json command runs this script at SessionStart (startup|resume|compact) with a 5 s timeout
cmd=$(jq -r '.hooks.SessionStart[] | select(.matcher == "startup|resume|compact") | .hooks[] | select(.command | contains("settings_check.py")) | "\(.command) \(.timeout)"' "$root/plugins/ordo/hooks/hooks.json")
[ "$cmd" = 'python3 "${CLAUDE_PLUGIN_ROOT}/hooks/settings_check.py" 5' ] && ok || bad "hooks.json SessionStart entry for settings_check.py: [$cmd]"
d=$(proj 'ordo max_parallel: 2.5\n')
out=$(cd "$d" && printf '{"cwd": "%s"}' "$d" | CLAUDE_PLUGIN_ROOT="$root/plugins/ordo" sh -c "${cmd% 5}" 2>/dev/null)
[ "$(jq -r .systemMessage <<<"$out")" = 'ordo: ignored "ordo max_parallel: 2.5" in the project CLAUDE.md; using 3 (default)' ] && ok || bad "the hooks.json command gives the notice: [$out]"

echo "test-settings-hook: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
