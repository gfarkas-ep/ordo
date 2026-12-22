#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/start_check.py (check, cleanup). Free: temp folder per case, no network, no model.
# Seam: script argv + HOME + a project folder -> stdout, stderr, exit code and the files left behind.
# HOME points at a temp folder, so the real ~/.claude.json and ~/.config are never read. Set START_CHECK=<path> to test
# another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
skill=$root/plugins/ordo/skills/projectrun
S=${START_CHECK:-$skill/start_check.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/start-check-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    rm -rf "$work"
  fi
}
trap cleanup EXIT

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }
command -v git >/dev/null || { echo "git is required" >&2; exit 2; }
command -v shasum >/dev/null || { echo "shasum is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

export HOME=$work/home
unset ORDO_USAGE_NOW
RUN=docs/projectruns/2026-12-20-shop
PP=docs/plans/2026-12-20-shop.md

# trust <project> <true|false>: write ~/.claude.json with the trust key for that path, plus a decoy secret elsewhere
trust() {
  python3 -I - "$1" "$2" <<'PY'
import json, os, sys
path, value = sys.argv[1], sys.argv[2] == "true"
d = {"oauthAccount": {"emailAddress": "decoy-person@example.com"}, "primaryApiKey": "sk-ant-decoy-0000",
     "projects": {"/elsewhere": {"hasTrustDialogAccepted": True, "lastCost": 12.5},
                  path: {"hasTrustDialogAccepted": value, "allowedTools": ["decoy-tool"]}}}
with open(os.path.join(os.environ["HOME"], ".claude.json"), "w") as f:
    json.dump(d, f)
PY
}
# fresh_reading: a 7-day reading captured now, through usage_capture.py itself
fresh_reading() {
  rm -f "${HOME:?}/.config/ordo/rate-limits.json"
  printf '{"rate_limits":{"seven_day":{"used_percentage":41,"resets_at":1999999999}}}' |
    python3 -I "$skill/usage_capture.py" || { echo "usage_capture failed" >&2; exit 2; }
}
# approved_plan <file> <title>: a plan in the consult-panel format, approved (Changes after the panel)
approved_plan() {
  mkdir -p "$(dirname "$1")"
  printf '# Plan: %s\n\n## Goal\nx\n\n## Tasks\n- T1 x. Depends on: none.\n\n## Changes after the panel\nUser approval: approved.\n\n## Progress\n' "$2" > "$1"
}

n=0
P=
# project: a fresh project that passes every check (sets P, the physical path of its root)
project() {
  n=$((n + 1)); mkdir -p "$work/p$n"; P=$(cd "$work/p$n" && pwd -P)
  rm -rf "${work:?}/home"; mkdir -p "$HOME"
  (cd "$P" && git init -q -b main . && git config user.email t@t && git config user.name t && git commit -q --allow-empty -m init) ||
    { echo "git init failed" >&2; exit 2; }
  mkdir -p "$P/docs/specs" "$P/docs/plans"
  printf '## Spec\n- AC1: x\n' > "$P/docs/specs/2026-12-20-shop.md"
  cat > "$P/$PP" <<'MD'
# Plan: shop launch (project plan)

## Goal
Shop launch.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1).

## Tasks
1. search. Depends on: none.
2. checkout. Depends on: none.

Target branch: main

## Changes after the panel
User approval 2026-12-20: approved.

## Combined check
2026-12-20: no overlaps; dependencies marked: none.

## Progress
MD
  for i in search checkout; do
    printf '## Spec\n- AC1: %s\n' "$i" > "$P/docs/specs/2026-12-20-$i.md"
    approved_plan "$P/docs/plans/2026-12-20-$i.md" "$i"
  done
  python3 -I "$skill/run_index.py" init "$P/$RUN" "$PP" \
    search docs/specs/2026-12-20-search.md docs/plans/2026-12-20-search.md \
    checkout docs/specs/2026-12-20-checkout.md docs/plans/2026-12-20-checkout.md || { echo "run_index init failed" >&2; exit 2; }
  trust "$P" true
  fresh_reading
}
# check: run the check on the current project; sets rc, out, err
check() { python3 -I "$S" check "$P" "$P/$RUN" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
# refused <name> <pattern>: exit 2 and a refusal line matching the pattern (extended regex)
refused() {
  if [ "$rc" = 2 ] && grep -qE -- "$2" <<<"$out"; then ok "$1"; else bad "$1 (rc=$rc out=[$out] err=[$err])"; fi
}
# passes <name>: exit 0
passes() { if [ "$rc" = 0 ]; then ok "$1"; else bad "$1 (rc=$rc out=[$out] err=[$err])"; fi; }
# refusals: the number of refusal lines
refusals() { grep -c '^refused: ' <<<"$out"; }

# ---------------------------------------------------------------- the passing project
project; check
passes "check: a fully prepared project passes (exit 0)"
[ "$(refusals)" = 0 ] && ok "check: a passing project prints no refusal line" || bad "check: refusal lines on a pass [$out]"

# ---------------------------------------------------------------- starting again (AC26): a run the usage guard stopped
# (run.md, Stop the run: one item done, one set back to waiting, another parked, a log entry, report.md) passes again
project
printf '| extra | waiting | docs/specs/2026-12-20-search.md | docs/plans/2026-12-20-search.md |\n' > "$work/row"
sed -i.bak "/^| checkout |/r $work/row" "$P/$RUN/index.md"
for s in "search done" "checkout parked" "extra waiting"; do
  python3 -I "$skill/run_index.py" set "$P/$RUN" $s || { echo "run_index set failed" >&2; exit 2; }
done
printf 'ctx\n' | python3 -I "$skill/decision_log.py" append "$P/$RUN" --item run --task usage-guard --plan-line "$PP: Stop at 90% 7-day usage" \
  --choice "stopped: 7-day usage 90% at or above 90%" --asked "whether to go on" --excerpt - >/dev/null || { echo "decision_log failed" >&2; exit 2; }
printf -- '- checkout: po ESCALATE (D-1)\n' >> "$P/$RUN/parked.md"
printf 'Stopped: 7-day usage 90%% at or above 90%% (D-2).\n' > "$P/$RUN/report.md"
check
passes "check: the folder of a run the usage guard stopped passes again (done, parked, waiting, a log entry, report.md)"

# ---------------------------------------------------------------- missing documents (AC2)
project; rm "$P/docs/specs/2026-12-20-shop.md"; check
refused "check: a missing project spec is refused and named" '^refused: missing project spec: docs/specs/2026-12-20-shop\.md$'
project; rm "$P/$PP"; check
refused "check: a missing project plan is refused and named" '^refused: missing project plan: docs/plans/2026-12-20-shop\.md$'
project; rm "$P/docs/specs/2026-12-20-checkout.md"; check
refused "check: a missing item spec is refused and named" '^refused: missing spec of item checkout: docs/specs/2026-12-20-checkout\.md$'
project; rm "$P/docs/plans/2026-12-20-search.md"; check
refused "check: a missing item plan is refused and named" '^refused: missing plan of item search: docs/plans/2026-12-20-search\.md$'

project; sed -i.bak 's|^Spec: .*|Spec: see the BA.|' "$P/$PP"; check
refused "check: a project plan that names no project spec under ## Requirements is refused" '^refused: project spec unknown: '
project; printf 'x\n' > "$P/docs/x.md"; sed -i.bak 's|docs/specs/2026-12-20-search.md|docs/x.md|' "$P/$RUN/index.md"; check
refused "check: an item spec outside docs/specs/ is refused" '^refused: spec of item search docs/x\.md is not under docs/specs/$'
project; rm -r "${P:?}/${RUN:?}"; check
refused "check: a missing run index is refused" '^refused: run index unreadable: '

# ---------------------------------------------------------------- approved plans (Assumption 1)
project; sed -i.bak '/Changes after the panel/d' "$P/docs/plans/2026-12-20-search.md"; check
refused "check: an item plan without Changes after the panel is refused" '^refused: plan of item search not approved: docs/plans/2026-12-20-search\.md has no "Changes after the panel" section$'
project; printf 'Superseded by docs/plans/2026-12-21-search.md.\n' | cat - "$P/docs/plans/2026-12-20-search.md" > "$work/t" && mv "$work/t" "$P/docs/plans/2026-12-20-search.md"; check
refused "check: an item plan marked superseded at its top is refused" '^refused: plan of item search not approved: .* marked not approved or superseded at its top$'
project; printf 'Not approved (user parked it).\n' | cat - "$P/$PP" > "$work/t" && mv "$work/t" "$P/$PP"; check
refused "check: a project plan marked not approved at its top is refused" '^refused: project plan not approved: docs/plans/2026-12-20-shop\.md is marked'
project; sed -i.bak '/Changes after the panel/d' "$P/$PP"; check
refused "check: a project plan without Changes after the panel is refused" '^refused: project plan not approved: docs/plans/2026-12-20-shop\.md has no'
# near miss: "superseded" below the first ## heading is plan text, not the top marker
project; printf '\n## Notes\nThe old search plan is superseded; not approved parts were cut.\n' >> "$P/docs/plans/2026-12-20-search.md"; check
passes "check: \"superseded\" or \"not approved\" below the first heading does not refuse (near miss)"

# ---------------------------------------------------------------- combined check (AC2)
project; sed -i.bak 's|^## Combined check$|## Combined checks to do|' "$P/$PP"; check
refused "check: a project plan without ## Combined check is refused" '^refused: no combined check: docs/plans/2026-12-20-shop\.md'

# ---------------------------------------------------------------- target branch (AC27)
project; sed -i.bak 's|^Target branch: main$|Target branch: release-2|' "$P/$PP"; check
refused "check: a target branch that does not exist is refused and named" '^refused: target branch missing: release-2 does not exist'
project; sed -i.bak '/^Target branch:/d' "$P/$PP"; check
refused "check: a project plan without a Target branch line is refused" '^refused: no target branch: docs/plans/2026-12-20-shop\.md'
project; git -C "$P" branch -q feature/q1; sed -i.bak 's|^Target branch: main$|Target branch: `feature/q1`.|' "$P/$PP"; check
passes "check: an existing feature branch in backticks with a final period passes"
project; git -C "$P" tag release-3; sed -i.bak 's|^Target branch: main$|Target branch: release-3|' "$P/$PP"; check
refused "check: a tag of that name is not a branch (near miss)" '^refused: target branch missing: release-3 '

# ---------------------------------------------------------------- transcripts/ git-ignored (Assumption 5)
project; printf '/transcripts/\n!/transcripts/keep\n' > "$P/$RUN/.gitignore"; check
refused "check: a run folder whose .gitignore un-ignores transcripts is refused" '^refused: transcripts not ignored: '
project; rm "$P/$RUN/.gitignore"; check
refused "check: a run folder with no .gitignore is refused" '^refused: transcripts not ignored: '

# ---------------------------------------------------------------- 7-day reading (AC5)
project; rm "$HOME/.config/ordo/rate-limits.json"; check
refused "check: no 7-day reading is refused" '^refused: no 7-day reading: '
# a stale reading that ORDO_USAGE_NOW would make look fresh: the check clears it
project; printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"2020-01-01T00:00:00Z"}\n' > "$HOME/.config/ordo/rate-limits.json"
ORDO_USAGE_NOW=1577836860 python3 -I "$S" check "$P" "$P/$RUN" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
refused "check: a stale reading is refused even with ORDO_USAGE_NOW set (cleared for the read)" '^refused: no 7-day reading: '

# ---------------------------------------------------------------- workspace trust (AC39)
project; trust "$P" false; check
refused "check: an untrusted project folder is refused, with the fix: run claude there once and accept" "^refused: not trusted: Claude Code does not trust $P: run .claude. in that folder once and accept the trust question\$"
project; trust "/elsewhere/other" true; check
refused "check: a project with no entry in ~/.claude.json is not trusted" '^refused: not trusted: '
project; rm "$HOME/.claude.json"; check
refused "check: no ~/.claude.json is trust unknown and refused" '^refused: trust unknown: '
project; printf '{"projects": [' > "$HOME/.claude.json"; check
refused "check: a malformed ~/.claude.json is trust unknown and refused" '^refused: trust unknown: '
project; printf '{"projects": {"%s": {"hasTrustDialogAccepted": "yes"}}}' "$P" > "$HOME/.claude.json"; check
refused "check: a trust value that is not true is refused (near miss)" '^refused: not trusted: '
# nothing else from ~/.claude.json is printed, on a pass or a refusal
for v in true false; do
  project; trust "$P" "$v"; check
  grep -qE 'decoy|sk-ant|elsewhere|lastCost|allowedTools' <<<"$out$err" && bad "check ($v): output holds other ~/.claude.json content [$out$err]" || ok "check ($v): nothing else from ~/.claude.json is printed"
done
# the root given through a symlink is matched on its physical path
project; ln -s "$P" "$work/link$n"; python3 -I "$S" check "$work/link$n" "$P/$RUN" >"$work/out" 2>&1; rc=$?; out=$(cat "$work/out")
passes "check: a project root given through a symlink matches the trust key of its physical path"

# trust_map <path> <true|false|none> ...: ~/.claude.json with one entry per pair (none: an entry without the key)
trust_map() {
  python3 -I - "$@" <<'PY'
import json, os, sys
a = sys.argv[1:]
projects = {}
for path, v in zip(a[::2], a[1::2]):
    projects[path] = {"allowedTools": []} if v == "none" else {"hasTrustDialogAccepted": v == "true"}
with open(os.path.join(os.environ["HOME"], ".claude.json"), "w") as f:
    json.dump({"projects": projects}, f)
PY
}
# a trusted parent folder does not count (AC39; T3e live run: `claude --bg` refused a separate repo root under a trusted
# ~/dev): the root itself, as given or physical, or its git top-level must carry the key
project; mkdir -p "$work/q$n/app"; mv "$P" "$work/q$n/app/shop"; P=$(cd "$work/q$n/app/shop" && pwd -P)
trust_map "$(dirname "$P")" true; check
refused "check: a child of a trusted folder is refused (a parent does not count)" '^refused: not trusted: '
trust_map "$(dirname "$P")" true "$P" none; check
refused "check: the project's own entry without the trust key does not borrow a trusted parent" '^refused: not trusted: '
trust_map "$(dirname "$P")" true "$P" false; check
refused "check: the project's own false entry is not overridden by a trusted parent" '^refused: not trusted: '
trust_map "$(dirname "$P")" true "$P" true; check
passes "check: the project's own true entry passes"
mkdir -p "$HOME/dev"; mv "$P" "$HOME/dev/shop"; P=$(cd "$HOME/dev/shop" && pwd -P); Hp=$(cd "$HOME" && pwd -P)
trust_map "$Hp/dev" true "$P" false "$Hp" true "$HOME" true; check
refused "check: a project under a trusted ~/dev and a trusted HOME with its own false entry is refused" '^refused: not trusted: '
trust_map "$(dirname "$P")/other" true; check
refused "check: a trusted sibling folder does not trust the project (near miss)" '^refused: not trusted: '
trust_map "$(cd "$HOME" && pwd -P)" true; mkdir -p "$HOME/proj"; check2() { python3 -I "$S" check "$HOME/proj" "$P/$RUN" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }; check2
refused "check: a trusted HOME alone does not trust a folder under it" '^refused: not trusted: '
trust_map "$Hp" true; check
refused "check: a project under a trusted HOME with no entry of its own is refused" '^refused: not trusted: '
# a root inside a repository: the git top-level's own trust counts, a folder between the two or above it does not
project; mkdir -p "$P/app/sub"
sub_check() { python3 -I "$S" check "$P/app/sub" "$P/$RUN" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
trust_map "$P" true; sub_check
grep -q '^refused: not trusted\|^refused: trust unknown' <<<"$out" && bad "check: a subfolder of a trusted git repo is refused [$out]" || ok "check: a root inside a trusted git repo passes the trust check (the git top-level counts)"
trust_map "$P/app" true; sub_check
refused "check: a trusted folder between the root and the git top-level does not count (near miss)" '^refused: not trusted: '
trust_map "$(dirname "$P")" true; sub_check
refused "check: a trusted folder above the git top-level does not count (near miss)" '^refused: not trusted: '
# a worktree is its own git top-level: it needs its own trust, the repo it belongs to does not give it
git -C "$P" worktree add -q "$P/.claude/worktrees/w1" -b w1 2>/dev/null || { echo "worktree add failed" >&2; exit 2; }
trust_map "$P" true; python3 -I "$S" check "$P/.claude/worktrees/w1" "$P/$RUN" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out")
refused "check: a worktree of a trusted repo with no entry of its own is refused (it is its own git top-level)" '^refused: not trusted: '
# cleanup refuses an empty or relative HOME
project; for h in "" "relative/home"; do
  HOME=$h python3 -I "$S" cleanup "$P" >"$work/out" 2>"$work/err"; rc=$?
  [ "$rc" = 1 ] && grep -q 'HOME' "$work/err" && ok "cleanup: HOME '$h' is refused (exit 1)" || bad "cleanup: HOME '$h' (rc=$rc err=[$(cat "$work/err")])"
done

# ---------------------------------------------------------------- every problem at once (AC2)
project
rm "$P/docs/specs/2026-12-20-shop.md" "$P/docs/plans/2026-12-20-checkout.md"
sed -i.bak -e 's|^## Combined check$|## Later|' -e 's|^Target branch: main$|Target branch: nope|' "$P/$PP"
rm "$P/$RUN/.gitignore" "$HOME/.config/ordo/rate-limits.json"; trust "$P" false
check
[ "$rc" = 2 ] && [ "$(refusals)" = 7 ] && ok "check: seven problems give seven refusal lines in one call" || bad "check: all problems at once (rc=$rc out=[$out])"
for p in 'missing project spec' 'missing plan of item checkout' 'no combined check' 'target branch missing' 'transcripts not ignored' 'no 7-day reading' 'not trusted'; do
  grep -q "^refused: $p" <<<"$out" && ok "check: all at once names: $p" || bad "check: all at once misses: $p"
done

# ---------------------------------------------------------------- cleanup (AC7)
# rec <project>: the record path, keyed by the SHA-256 of the physical root path (independent of the script)
rec() { echo "$HOME/.config/ordo/projectrun-allow/$(printf '%s' "$1" | shasum -a 256 | cut -c1-16).json"; }
# settings_fixture: a settings.local.json in Claude Code's 2-space layout, with run rules, own rules and other keys
settings_fixture() {
  mkdir -p "$P/.claude"
  cat > "$P/.claude/settings.local.json" <<'JSON'
{
  "permissions": {
    "allow": [
      "Bash(npm test:*)",
      "Bash(git commit:*)",
      "Bash(git worktree add:*)",
      "Read(./docs/**)"
    ],
    "deny": [
      "Bash(git commit:*)"
    ]
  },
  "env": {
    "NAME": "café"
  }
}
JSON
}
cl() { python3 -I "$S" cleanup "$P" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }

project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"
printf '{"rules": ["Bash(git commit:*)", "Bash(git worktree add:*)", "Bash(git merge --no-ff:*)"]}\n' > "$(rec "$P")"
cp "$P/.claude/settings.local.json" "$work/before.json"
cl
[ "$rc" = 0 ] && ok "cleanup: exit 0" || bad "cleanup: exit (rc=$rc err=[$err])"
python3 -I - "$P/.claude/settings.local.json" <<'PY' && ok "cleanup: only the recorded rules leave allow; deny, own rules and other keys stay" || bad "cleanup: wrong result [$(cat "$P/.claude/settings.local.json")]"
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
assert d == {"permissions": {"allow": ["Bash(npm test:*)", "Read(./docs/**)"], "deny": ["Bash(git commit:*)"]},
             "env": {"NAME": "café"}}, d
PY
d=$(diff "$work/before.json" "$P/.claude/settings.local.json")
[ "$(grep -c '^[<>]' <<<"$d")" = 2 ] && [ "$(grep -c '^<' <<<"$d")" = 2 ] && [ "$(grep -c '^<.*git \(commit\|worktree add\)' <<<"$d")" = 2 ] &&
  ok "cleanup: every other line of a 2-space file stays byte for byte" || bad "cleanup: other lines changed [$d]"
[ ! -e "$(rec "$P")" ] && ok "cleanup: the record is removed" || bad "cleanup: the record stays"
grep -qx 'removed: Bash(git commit:\*)' <<<"$out" && grep -qx 'removed: Bash(git worktree add:\*)' <<<"$out" && ! grep -q 'merge' <<<"$out" &&
  ok "cleanup: names each removed rule, not a recorded rule that was not there" || bad "cleanup: output [$out]"

# near miss: a rule close to a recorded one but not equal stays; another project's record is not used
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"
printf '{"rules": ["Bash(git commit :*)"]}\n' > "$(rec "$P")"
printf '{"rules": ["Bash(npm test:*)"]}\n' > "$(rec /some/other/project)"
cp "$P/.claude/settings.local.json" "$work/before.json"; cl
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$P/.claude/settings.local.json" && ok "cleanup: a near-equal rule and another project's record change nothing (near miss)" || bad "cleanup: near miss changed the file (rc=$rc)"

# a record with deny rules (0.32.0): only the recorded deny entries leave permissions.deny; an allow-only record (above)
# never touches deny
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"
printf '{"rules": ["Bash(git worktree add:*)"], "deny": ["Bash(git commit:*)", "Edit(//x/.git/**)"]}\n' > "$(rec "$P")"; cl
python3 -I - "$P/.claude/settings.local.json" <<'PY' && ok "cleanup: a deny record removes only its deny entries, the user's allow entry of the same text stays" || bad "cleanup: deny record [$(cat "$P/.claude/settings.local.json")]"
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
assert d["permissions"] == {"allow": ["Bash(npm test:*)", "Bash(git commit:*)", "Read(./docs/**)"], "deny": []}, d
PY
grep -qx 'removed deny: Bash(git commit:\*)' <<<"$out" && ! grep -q 'x/.git' <<<"$out" && [ ! -e "$(rec "$P")" ] && ok "cleanup: names each removed deny rule" || bad "cleanup: deny output [$out]"
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"; printf '{"rules": [], "deny": "Bash(git commit:*)"}\n' > "$(rec "$P")"
cp "$P/.claude/settings.local.json" "$work/before.json"; cl
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$P/.claude/settings.local.json" && [ -e "$(rec "$P")" ] && ok "cleanup: a record whose deny is not a list exits 1 and changes nothing" || bad "cleanup: malformed deny (rc=$rc)"

project; settings_fixture; cp "$P/.claude/settings.local.json" "$work/before.json"; cl
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$P/.claude/settings.local.json" && grep -q '^cleanup: no run allow rules recorded' <<<"$out" &&
  ok "cleanup: no record leaves settings.local.json untouched" || bad "cleanup: no record (rc=$rc out=[$out])"

project; mkdir -p "$P/.claude" "$(dirname "$(rec "$P")")"; printf '{"permissions": {"allow": [' > "$P/.claude/settings.local.json"
printf '{"rules": ["Bash(git commit:*)"]}\n' > "$(rec "$P")"; cp "$P/.claude/settings.local.json" "$work/before.json"; cl
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$P/.claude/settings.local.json" && [ -e "$(rec "$P")" ] &&
  ok "cleanup: a malformed settings.local.json exits 1, changes nothing, keeps the record" || bad "cleanup: malformed settings (rc=$rc err=[$err])"

project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"; printf '{"rules": "Bash(git commit:*)"}\n' > "$(rec "$P")"
cp "$P/.claude/settings.local.json" "$work/before.json"; cl
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$P/.claude/settings.local.json" && ok "cleanup: a malformed record exits 1 and changes nothing" || bad "cleanup: malformed record (rc=$rc)"

project; settings_fixture; mv "$P/.claude/settings.local.json" "$work/real.json"; ln -s "$work/real.json" "$P/.claude/settings.local.json"
mkdir -p "$(dirname "$(rec "$P")")"; printf '{"rules": ["Bash(git commit:*)"]}\n' > "$(rec "$P")"; cp "$work/real.json" "$work/before.json"; cl
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$work/real.json" && [ -L "$P/.claude/settings.local.json" ] && ok "cleanup: a symlinked settings.local.json is not followed (exit 1, nothing changed)" || bad "cleanup: symlink (rc=$rc)"

project; mkdir -p "$(dirname "$(rec "$P")")"; printf '{"rules": ["Bash(git commit:*)"]}\n' > "$(rec "$P")"; cl
[ "$rc" = 0 ] && [ ! -e "$(rec "$P")" ] && [ ! -e "$P/.claude/settings.local.json" ] && ok "cleanup: no settings.local.json: the record is removed, no settings file made" || bad "cleanup: no settings file (rc=$rc err=[$err])"

# ---------------------------------------------------------------- the run marker (spec AC7, assumption 21)
# env_of <file> [key]: env.<key> (default ORDO_PROJECTRUN), "-" when there is none
env_of() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("env", {}).get(sys.argv[2], "-"))' "$1" "${2:-ORDO_PROJECTRUN}"; }
# cleanup removes a crashed run's recorded marker like its rules, prints it, keeps the user's other env keys
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"
python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); d["env"]["ORDO_PROJECTRUN"]=sys.argv[2]; json.dump(d, open(sys.argv[1], "w"), indent=2)' "$P/.claude/settings.local.json" "$P/$RUN"
printf '{"rules": ["Bash(git worktree add:*)"], "env": {"ORDO_PROJECTRUN": "%s"}}\n' "$P/$RUN" > "$(rec "$P")"; cl
[ "$rc" = 0 ] && [ "$(env_of "$P/.claude/settings.local.json")" = "-" ] && [ "$(env_of "$P/.claude/settings.local.json" NAME)" = "café" ] && [ ! -e "$(rec "$P")" ] &&
  ok "cleanup: a recorded marker is removed, the user's other env key and the record handling stay" || bad "cleanup: marker (rc=$rc) [$(cat "$P/.claude/settings.local.json")]"
grep -qxF "removed env: ORDO_PROJECTRUN=$P/$RUN" <<<"$out" && ok "cleanup: names the removed marker" || bad "cleanup: marker output [$out]"
# near miss: the file holds another value than the recorded one: it stays
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"
python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); d["env"]["ORDO_PROJECTRUN"]="/other/run"; json.dump(d, open(sys.argv[1], "w"), indent=2)' "$P/.claude/settings.local.json"
printf '{"rules": [], "env": {"ORDO_PROJECTRUN": "%s"}}\n' "$P/$RUN" > "$(rec "$P")"; cl
[ "$rc" = 0 ] && [ "$(env_of "$P/.claude/settings.local.json")" = "/other/run" ] && ! grep -q 'removed env' <<<"$out" && ok "cleanup: a marker with another value than the recorded one stays (near miss)" || bad "cleanup: changed marker (rc=$rc) [$out]"
# a record whose env is not an object of strings exits 1 and changes nothing
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"; printf '{"rules": [], "env": "x"}\n' > "$(rec "$P")"
cp "$P/.claude/settings.local.json" "$work/before.json"; cl
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$P/.claude/settings.local.json" && [ -e "$(rec "$P")" ] && ok "cleanup: a record whose env is malformed exits 1 and changes nothing" || bad "cleanup: malformed env record (rc=$rc)"
# check refuses a marker the record does not explain, with the fix
project; mkdir -p "$P/.claude"; printf '{"env": {"ORDO_PROJECTRUN": "/some/run"}}\n' > "$P/.claude/settings.local.json"; check
refused "check: an ORDO_PROJECTRUN env entry no record explains is refused, with the fix (remove it)" '^refused: .*ORDO_PROJECTRUN.*remove that entry'
[ "$(refusals)" = 1 ] && ok "check: the unexplained marker is one refusal line" || bad "check: marker refusal count [$out]"
# near misses: another env key, a marker the record explains, and no local settings pass
project; mkdir -p "$P/.claude"; printf '{"env": {"NAME": "x", "ORDO_PROJECTRUN_X": "y"}}\n' > "$P/.claude/settings.local.json"; check
passes "check: other env keys do not refuse (near miss)"
project; mkdir -p "$P/.claude" "$(dirname "$(rec "$P")")"; printf '{"env": {"ORDO_PROJECTRUN": "/some/run"}}\n' > "$P/.claude/settings.local.json"
printf '{"rules": [], "env": {"ORDO_PROJECTRUN": "/some/run"}}\n' > "$(rec "$P")"; check
passes "check: a marker the record explains does not refuse (near miss)"
project; mkdir -p "$P/.claude" "$(dirname "$(rec "$P")")"; printf '{"env": {"ORDO_PROJECTRUN": "/some/run"}}\n' > "$P/.claude/settings.local.json"
printf '{"rules": [], "env": {"ORDO_PROJECTRUN": "/other/run"}}\n' > "$(rec "$P")"; check
refused "check: a marker with another value than the record's is refused" '^refused: .*ORDO_PROJECTRUN'

echo "test-start-check: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
