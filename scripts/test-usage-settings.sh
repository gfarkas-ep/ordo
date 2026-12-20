#!/bin/bash
# Tests for the `settings` line of plugins/ordo/hooks/usage_log.py (written at SessionStart startup|clear when usage_log
# is on). Free: temp HOME, fixture CLAUDE.md files, piped dummy payloads, no network, no Claude run.
# Seam: hook stdin + project CLAUDE.md + $HOME/.claude/CLAUDE.md -> ~/.config/ordo/usage.jsonl, stdout, stderr, exit code.
# Misses: changes in the real Claude Code SessionStart payload. Set USAGE_LOG=<path> to test another script.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
hook=${USAGE_LOG:-$root/plugins/ordo/hooks/usage_log.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/usage-settings-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null || true
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

export CLAUDE_PLUGIN_ROOT="$root/plugins/ordo"
export HOME="$work/home"
mkdir -p "$HOME/.claude"
GLOBAL="$HOME/.claude/CLAUDE.md"
LOGDIR="$HOME/.config/ordo"
LOG="$LOGDIR/usage.jsonl"
proj="$work/proj"
mkdir -p "$proj"

fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }

# fire <source> [session id]: runs the hook on a SessionStart payload (cwd $proj); sets out, err, rc
fire() {
  local p
  p=$(jq -nc --arg src "$1" --arg sid "${2-sid-one}" --arg cwd "$proj" '{hook_event_name:"SessionStart",source:$src,cwd:$cwd,session_id:$sid}')
  out=$(cd "$proj" && printf '%s' "$p" | python3 "$hook" 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}
quiet() { [ "$rc" = 0 ] && [ -z "$out" ] && [ -z "$err" ]; }
reset_log() { rm -rf "$HOME/.config"; }
set_proj() { printf -- "$1" > "$proj/CLAUDE.md"; }
set_global() { printf -- "$1" > "$GLOBAL"; }
clear_files() { rm -f "$proj/CLAUDE.md" "$GLOBAL"; }
mode_of() { python3 -c 'import os,sys;print(oct(os.stat(sys.argv[1]).st_mode & 0o777)[2:])' "$1"; }
# settings_of: the settings array of the one settings line in the log, compact JSON (empty when there is none)
settings_of() { [ -f "$LOG" ] && jq -c 'select(.kind=="settings") | .settings' "$LOG"; }
n_settings() { if [ -f "$LOG" ]; then jq -c 'select(.kind=="settings")' "$LOG" | wc -l | tr -d ' '; else echo 0; fi; }
# case_eq <label> <expected settings JSON>: the last fire was quiet, wrote one settings line, and its array is exactly that
case_eq() {
  local want got
  want=$(jq -c . <<<"$2"); got=$(settings_of)
  if quiet && [ "$(n_settings)" = 1 ] && [ "$got" = "$want" ]; then pass "$1"; else fail "$1: want $want got [$got] (rc=$rc err=[$err])"; fi
}
e() { printf '{"key":"%s","level":"%s","value":"%s"}' "$1" "$2" "$3"; }

# ---- both levels, one entry per level when a key is set at both; switches on and off
reset_log; clear_files
set_proj 'ordo usage_log: on\nordo spike: on\nordo guard_hook: off\nordo max_parallel: 4\n'
set_global 'ordo qa_check: off\nordo spike: off\nordo max_parallel: 2\n'
fire startup
case_eq "both levels: project and global entries, a key set at both has one entry per level, switches on and off" \
  "[$(e guard_hook project off),$(e spike project on),$(e usage_log project on),$(e max_parallel project 4),$(e qa_check global off),$(e spike global off),$(e max_parallel global 2)]"
[ "$(jq -r 'select(.kind=="settings") | [.session, (keys|join(","))] | join(" ")' "$LOG")" = "$(printf '%s' sid-one | shasum -a 256 | cut -c1-12) kind,session,settings,time" ] \
  && pass "settings line: fields time, kind, session code, settings only" || fail "settings line fields: $(cat "$LOG")"
[ "$(jq -r .kind "$LOG" | tr '\n' ' ')" = "start settings " ] && pass "start line first, then the settings line" || fail "line order: $(jq -r .kind "$LOG" | tr '\n' ' ')"

# ---- integer (normalised as the settings hook reads it), enums, domain_skills list
reset_log; clear_files
set_proj 'ordo usage_log: on\nordo spike_minutes: 007\nordo watch_check_by: model\nordo addon_scope: project\nordo project_type: long_lived\nordo domain_skills: frontend-design, anthropic-skills:pdf ,x_y\n'
set_global 'ordo addon_scope: ask\nordo project_type: prototype\nordo reader_cap_tokens: 123456789012345678\n'
fire clear
case_eq "integer normalised, enums, project_type project only, domain_skills as a list of names; removed watch_check_by not logged" \
  "[$(e usage_log project on),$(e spike_minutes project 7),$(e addon_scope project project),$(e project_type project long_lived),{\"key\":\"domain_skills\",\"level\":\"project\",\"value\":[\"frontend-design\",\"anthropic-skills:pdf\",\"x_y\"]},$(e reader_cap_tokens global 123456789012345678),$(e addon_scope global ask)]"

# ---- the logged value keys are the value settings before item 32 (settings_check.py KEYS at commit b447af4) minus the
# two removed ones: a valid line of every one of them, at both levels, logs exactly those keys
BEFORE="watch_check_minutes watch_report_minutes long_run_seconds max_parallel max_parallel_tests reader_threshold_tokens reader_threshold_files reader_cap_tokens reader_cap_files addon_max_lines spike_minutes watch_check_by addon_scope project_type domain_skills"
reset_log; clear_files
lines=
for k in $BEFORE; do
  case $k in addon_scope) v=project;; project_type) v=prototype;; domain_skills) v=a-b;; watch_check_by) v=model;; *) v=7;; esac
  lines="${lines}ordo $k: $v\n"
done
set_proj "ordo usage_log: on\n$lines"; set_global "$lines"
fire startup
want=$(for k in $BEFORE; do printf '%s\n' "$k"; done | grep -vxE 'watch_report_minutes|watch_check_by' | sort | tr '\n' ' ')
got_p=$(settings_of | jq -r '.[] | select(.level=="project" and .key!="usage_log") | .key' | sort | tr '\n' ' ')
got_g=$(settings_of | jq -r '.[] | select(.level=="global") | .key' | sort | tr '\n' ' ')
want_g=$(printf '%s' "$want" | tr ' ' '\n' | grep -vx project_type | tr '\n' ' ')
if quiet && [ "$got_p" = "$want" ] && [ "$got_g" = "$want_g" ]; then pass "logged value keys: the earlier list minus watch_report_minutes and watch_check_by, at both levels"
else fail "logged value keys: want [$want] / [$want_g] got [$got_p] / [$got_g]"; fi

# ---- invalid lines skipped; the last valid line in a file wins
reset_log; clear_files
set_proj 'ordo usage_log: on\nordo max_parallel: 3\nordo max_parallel: 0\nordo long_run_seconds: 5 min\nordo watch_check_by: fast\nordo qa_check: maybe\nordo plan_review: OFF\n- ordo spike: off\nordo domain_skills: a b\nordo addon_max_lines: 1234567890123456789\nordo max_parallel_tests: 8\nordo max_parallel_tests: 9\n'
fire startup
case_eq "invalid lines (0, text after a number, bad enum, bad switch value, bullet, name with a space, 19 digits) skipped; last valid line wins" \
  "[$(e usage_log project on),$(e max_parallel project 3),$(e max_parallel_tests project 9)]"

# ---- keys off the list and free text never logged
reset_log; clear_files
set_proj 'ordo usage_log: on\nordo project_type_goal: CANARY_GOAL_secret\nordo madeup_key: 5\nordo usage_logs: on\nordo madeup_switch: off\nCANARY_PROSE_line ordo spike: off\n'
set_global 'ordo project_type_goal: CANARY_GOAL_global\n'
fire startup
case_eq "unknown keys and free-text keys (project_type_goal) skipped" "[$(e usage_log project on)]"
! grep -q CANARY "$LOG" && pass "no free text from either file in the log" || fail "free text leaked: $(cat "$LOG")"

# ---- hostile domain_skills values never logged: the whole entry is dropped, and no earlier line takes its place
reset_log; clear_files
long=$(printf 'sk-ant-api03-%070d' 0)
set_proj "ordo usage_log: on\nordo domain_skills: good-skill\nordo domain_skills: ok, /CANARY_PATH/etc\n"
set_global "ordo domain_skills: $long\n"
fire startup
case_eq "hostile domain_skills (a path, an over-long token) dropped at both levels" "[$(e usage_log project on)]"
for v in 'CANARY_UPPER' 'a"b' 'x<CANARY>' 'name@example.com' 'a..b/c' '$(CANARY)' 'tab:'; do
  reset_log; set_proj "ordo usage_log: on\nordo domain_skills: $v\n"; rm -f "$GLOBAL"
  fire startup
  if quiet && [ "$(settings_of)" = "[$(e usage_log project on)]" ]; then pass "hostile domain_skills [$v] not logged"; else fail "hostile [$v]: $(cat "$LOG" 2>/dev/null)"; fi
done

# ---- resume and compact write no settings line (and no start line), startup and clear do
reset_log; clear_files; set_proj 'ordo usage_log: on\nordo max_parallel: 4\n'
fire resume; fire compact
quiet && [ ! -e "$LOG" ] && pass "resume and compact: no settings line" || fail "resume/compact wrote: $(cat "$LOG" 2>/dev/null)"
fire startup; fire clear sid-two
[ "$(n_settings)" = 2 ] && pass "startup and clear: one settings line each" || fail "startup+clear: $(cat "$LOG" 2>/dev/null)"

# ---- usage_log off or unset: nothing written
for c in 'ordo usage_log: off\nordo max_parallel: 4\n' 'ordo max_parallel: 4\n'; do
  reset_log; clear_files; set_proj "$c"; set_global 'ordo qa_check: off\n'
  fire startup
  quiet && [ ! -e "$HOME/.config" ] && pass "usage_log off or unset [$c]: nothing written" || fail "off [$c]: $(cat "$LOG" 2>/dev/null)"
done
reset_log; clear_files; set_proj 'ordo usage_log: off\n'; set_global 'ordo usage_log: on\nordo max_parallel: 4\n'
fire startup
quiet && [ ! -e "$HOME/.config" ] && pass "project off beats global on: nothing written" || fail "project off over global on"

# ---- usage_log on only globally: global entries, no project entry
reset_log; clear_files; set_global 'ordo usage_log: on\nordo stall_watch: off\n'
fire startup
case_eq "usage_log on globally only: global entries" "[$(e stall_watch global off),$(e usage_log global on)]"

# ---- file mode 600, dir 700, even under umask 000
reset_log; clear_files; set_proj 'ordo usage_log: on\nordo max_parallel: 4\n'
(umask 000; fire startup)
[ "$(mode_of "$LOG")" = 600 ] && [ "$(mode_of "$LOGDIR")" = 700 ] && [ "$(n_settings)" = 1 ] && pass "settings line written to a file of mode 600 in a dir of mode 700" || fail "modes file=$(mode_of "$LOG") dir=$(mode_of "$LOGDIR")"

echo
if [ "$fails" -eq 0 ]; then echo "all passed"; else echo "$fails failed"; exit 1; fi
