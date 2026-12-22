#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/run_files.py (park, write, roadmap-final): the run session's only way to write
# a root file (spec AC50; Claude Code refuses Edit and Write in a background session's shared checkout). Free: temp
# project per case, no network, no model.
# Seam: script argv + stdin + a project root with a run folder -> stdout, stderr, exit code and the files in the project.
# The fake secret is built from parts at run time, so this file holds no whole token.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
skill=$root/plugins/ordo/skills/projectrun
F=${RUN_FILES:-$skill/run_files.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/run-files-test.XXXXXX")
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
P=; RF=
# newproject: a project root with ROADMAP.md and a run folder of items alpha, beta, gamma, delta (run_index.py init)
newproject() {
  n=$((n + 1)); P=$work/p$n; RF=$P/docs/projectruns/2026-12-20-demo; mkdir -p "$P/docs/plans"
  printf '# Plan\n' > "$P/docs/plans/demo.md"
  local args=() i
  for i in alpha beta gamma delta; do args+=("$i" "docs/specs/$i.md" "docs/plans/$i.md"); done
  python3 -I "$skill/run_index.py" init "$RF" docs/plans/demo.md "${args[@]}" >/dev/null 2>&1 || { echo "fixture: run_index init failed" >&2; exit 2; }
  cat > "$P/ROADMAP.md" <<'RM'
# Roadmap

## Current goal
Build the demo.
Plan: docs/plans/demo.md
Run: docs/projectruns/2026-12-20-demo/
Items:
- alpha: docs/specs/alpha.md, plan docs/plans/alpha.md
- beta: docs/specs/beta.md, plan docs/plans/beta.md
- gamma: docs/specs/gamma.md, plan docs/plans/gamma.md
- delta: docs/specs/delta.md, plan docs/plans/delta.md

## Roadmap
- Items: not a goal line
- alpha: later text stays
RM
}
# rf <args...>: one call with stdin from $work/in (empty by default); sets rc, out, err
: > "$work/in"
rf() { python3 -I "$F" "$@" <"$work/in" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
# logpark <item> <reason>: a decision log entry D-<n> the way the run writes it when it parks an item
logpark() {
  printf 'ctx\n' | python3 -I "$skill/decision_log.py" append "$RF" --item "$1" --task T1 --plan-line p --choice "parked: $2" --asked a --excerpt - >/dev/null 2>&1
}
refused() { # refused <label>: rc 2, nothing on stdout, a line on stderr, no traceback
  if [ "$rc" = 2 ] && [ -z "$out" ] && [ -n "$err" ] && ! printf '%s' "$err" | grep -q Traceback; then ok "refused: $1"
  else bad "refused: $1 (rc=$rc out=[$out] err=[$err])"; fi
}
snap() { (cd "$P" && find . -type f ! -path './.git/*' | LC_ALL=C sort | xargs cksum) 2>/dev/null | cksum; }

# ---------------------------------------------------------------- park: the line is built from the decision log entry
newproject; logpark alpha "6 blocked calls reached the limit of 5, rule run-push"
rf park "$RF" alpha D-1
[ "$rc" = 0 ] && [ -z "$out" ] && ok "park: exit 0, nothing on stdout" || bad "park (rc=$rc out=[$out] err=[$err])"
[ "$(cat "$RF/parked.md")" = '# Parked items
- alpha: 6 blocked calls reached the limit of 5, rule run-push (D-1)' ] && ok "park: the line is the entry's reason and its ID under the heading" || bad "parked.md: [$(cat "$RF/parked.md")]"
before=$(snap); rf park "$RF" alpha D-1
[ "$rc" = 0 ] && [ "$(snap)" = "$before" ] && ok "park: the same item again changes nothing (a restart)" || bad "park rerun (rc=$rc err=[$err])"
logpark beta "po escalated"; rf park "$RF" beta D-2
[ "$(grep -c '^- ' "$RF/parked.md")" = 2 ] && [ "$(tail -1 "$RF/parked.md")" = '- beta: po escalated (D-2)' ] && ok "park: a second item adds its own line" || bad "second park: [$(cat "$RF/parked.md")]"
# near misses: nothing changes
before=$(snap)
rf park "$RF" gamma D-9; refused "an ID with no entry"
rf park "$RF" gamma D-1; refused "an entry that belongs to another item"
rf park "$RF" nosuch D-1; refused "an item that is not in the index"
rf park "$RF" gamma "D-1;x"; refused "a bad ID"
printf 'ctx\n' | python3 -I "$skill/decision_log.py" append "$RF" --item gamma --task T1 --plan-line p --choice "stopped: usage" --asked a --excerpt - >/dev/null 2>&1
before=$(snap); rf park "$RF" gamma D-3; refused "an entry whose choice is not 'parked: ...'"
[ "$(snap)" = "$before" ] && ok "park refusals: the run folder is as before" || bad "a refused park wrote"
rf park; refused "no arguments"
newproject; rf park "$RF" alpha D-1; refused "a run folder with no decisions.md"

# ---------------------------------------------------------------- write: a run-folder file from stdin, redacted as it is written
newproject
printf '# Report\n\nline two\nAWS key AKIA%s end\n' "FAKE0EXAMPLE0000" > "$work/in"
rf write "$RF" report.md
[ "$rc" = 0 ] && ok "write report.md: exit 0" || bad "write (rc=$rc err=[$err])"
[ "$(cat "$RF/report.md")" = '# Report

line two
AWS key <REDACTED> end' ] && ok "write: the text as given, a secret replaced with <REDACTED>" || bad "report.md: [$(cat "$RF/report.md")]"
case "$err$out" in *FAKE0EXAMPLE*) bad "a secret was printed";; *) ok "write: no secret printed";; esac
case "$err" in *redacted*) ok "write: the redaction is named on stderr";; *) bad "no redaction note (err=[$err])";; esac
printf 'x\n' > "$work/in"; rf write "$RF" report.md
[ "$rc" = 0 ] && [ "$(cat "$RF/report.md")" = x ] && ok "write: an existing report is replaced whole" || bad "rewrite: [$(cat "$RF/report.md")]"
printf 'cmp\n' > "$work/in"; rf write "$RF" evals/alpha-2.comparison.md
[ "$rc" = 0 ] && [ "$(cat "$RF/evals/alpha-2.comparison.md")" = cmp ] && ok "write: an eval comparison file (evals/ made when missing)" || bad "comparison (rc=$rc err=[$err])"
[ -z "$(find "$RF" -name '.decision-log-*')" ] && ok "write: no temp file left" || bad "temp file left"
before=$(snap)
for name in ../report.md /abs/report.md decisions.md index.md parked.md report.md.bak evals/x.md evals/../report.md evals/alpha-2.results.json 'evals/a b-1.comparison.md' ROADMAP.md; do
  rf write "$RF" "$name"; refused "write to '$name'"
done
: > "$work/in"; rf write "$RF" report.md; refused "an empty stdin"
printf 'y\n' > "$work/in"; rf write "$P/docs" report.md; refused "a folder that is no run folder"
[ "$(snap)" = "$before" ] && ok "write refusals: the project is as before" || bad "a refused write changed the project"
[ "$(cat "$RF/report.md")" = x ] && ok "write: a refused write leaves the old report" || bad "report lost"

# ---------------------------------------------------------------- roadmap-final: the end's status on each Items line
newproject; logpark gamma "spec gap"
python3 -I "$skill/run_index.py" set "$RF" alpha "done" >/dev/null; python3 -I "$skill/run_index.py" set "$RF" gamma parked >/dev/null
python3 -I "$skill/run_index.py" set "$RF" delta running >/dev/null; rf park "$RF" gamma D-1
cp "$P/ROADMAP.md" "$work/rm-before"
rf roadmap-final "$RF"
[ "$rc" = 0 ] && [ -z "$out" ] && ok "roadmap-final: exit 0, nothing on stdout" || bad "roadmap-final (rc=$rc out=[$out] err=[$err])"
want=$(sed -e 's|^- alpha: docs/specs/alpha.md, plan docs/plans/alpha.md$|& (final: done)|' \
  -e 's|^- beta: docs/specs/beta.md, plan docs/plans/beta.md$|& (final: not started)|' \
  -e 's|^- gamma: docs/specs/gamma.md, plan docs/plans/gamma.md$|& (final: parked, D-1)|' \
  -e 's|^- delta: docs/specs/delta.md, plan docs/plans/delta.md$|& (final: not started)|' "$work/rm-before")
# the sed above also hits the later `- alpha:` line? no: its text differs, so it stays
[ "$(cat "$P/ROADMAP.md")" = "$want" ] && ok "roadmap-final: done, parked with its ID, waiting and running as not started; every other line as before" || bad "ROADMAP: $(diff "$work/rm-before" "$P/ROADMAP.md")"
grep -qx -- '- alpha: later text stays' "$P/ROADMAP.md" && grep -qx -- '- Items: not a goal line' "$P/ROADMAP.md" && ok "roadmap-final: lines outside the Items list of the current goal are untouched" || bad "outside lines changed"
cp "$P/ROADMAP.md" "$work/rm-once"; rf roadmap-final "$RF"
cmp -s "$work/rm-once" "$P/ROADMAP.md" && ok "roadmap-final: a second call changes nothing" || bad "second call changed ROADMAP"
python3 -I "$skill/run_index.py" set "$RF" beta "done" >/dev/null; rf roadmap-final "$RF"
grep -qx -- '- beta: docs/specs/beta.md, plan docs/plans/beta.md (final: done)' "$P/ROADMAP.md" && [ "$(grep -c 'final:' "$P/ROADMAP.md")" = 4 ] && ok "roadmap-final: a changed status replaces the old one" || bad "changed status: $(cat "$P/ROADMAP.md")"
# refusals: ROADMAP unchanged
newproject; python3 -I "$skill/run_index.py" set "$RF" alpha parked >/dev/null; before=$(snap)
rf roadmap-final "$RF"; refused "a parked item with no line in parked.md"
[ "$(snap)" = "$before" ] && ok "roadmap-final refusal: nothing written" || bad "refused roadmap-final wrote"
newproject; rm "$P/ROADMAP.md"; rf roadmap-final "$RF"; refused "no ROADMAP.md"
newproject; mv "$P/ROADMAP.md" "$P/real.md"; ln -s real.md "$P/ROADMAP.md"; rf roadmap-final "$RF"; refused "ROADMAP.md a symlink"
newproject; sed -i.bak '/^Items:$/d' "$P/ROADMAP.md"; rm "$P/ROADMAP.md.bak"; rf roadmap-final "$RF"; refused "no Items: line in the current goal"
newproject; rf roadmap-final "$P/docs"; refused "a folder that is no run folder"

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
