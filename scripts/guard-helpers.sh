#!/bin/bash
# Shared helpers of the Bash guard's test scripts (sourced, not run): the throwaway folder, run_guard, the payload checks
# sample and raw, and for the run mode run_fixture, rsample and wsample. The sourcing script sets the shell options, sets
# finished=1 at its end and prints its own summary from $total and $fails.
# Seam: hook stdin -> stdout + exit code. Set GUARD=<path> to test another script (used for the red run).

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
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

hd=$root/plugins/ordo/skills/projectrun   # the run's helpers: their arguments are text
# shellcheck disable=SC2034 # wt, dl and f are used by the sourcing scripts
# run_fixture: sets rp (the project), rf (its run folder), wt, dl and f (decision_log.py append and its options)
# A project with a run folder whose project plan names target branch main. As in a run, the root is on the run branch;
# worktrees: tgt on main (no run makes one: the guard must hold there too), item on an item branch, oth on a user's
# branch, det detached. The guard reads git's files only; git here only builds the fixture.
run_fixture() {
  rp=$(mkdir -p "$work/rp" && cd "$work/rp" && pwd -P)
  rf=$rp/docs/projectruns/2026-12-20-shop
  mkdir -p "$rf" "$rp/docs/plans"
  printf '# Project run 2026-12-20-shop\n\nProject plan: docs/plans/2026-12-20-shop.md\n\n## Status\n' > "$rf/index.md"
  printf '# Plan: shop\n\n## Items\n1. search.\n\nTarget branch: `main`\n\n## Changes after the panel\nok\n' > "$rp/docs/plans/2026-12-20-shop.md"
  (cd "$rp" && git init -q -b main . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init &&
  git branch projectrun/2026-12-20-shop && git branch projectrun/2026-12-20-shop-search && git branch other &&
  git switch -q projectrun/2026-12-20-shop && git worktree add -q .claude/worktrees/tgt main &&
  git worktree add -q --detach .claude/worktrees/det main &&
  git worktree add -q .claude/worktrees/item projectrun/2026-12-20-shop-search &&
  git worktree add -q .claude/worktrees/oth other) || { echo "run-mode fixture: git failed" >&2; exit 2; }
  wt=$rp/.claude/worktrees
  mkdir -p "$fakehome/.claude/projects/p" "$rp/src" "$rp/scripts"
  dl="python3 -I $hd/decision_log.py append"; f="--item a --task t --plan-line p --choice c --asked q"
}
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
# wsample <family> <command>: denied with the marker, allowed without it
wsample() { rsample deny "$1" "$rp" "$2"; rsample allow - "$rp" "$2" -; }
