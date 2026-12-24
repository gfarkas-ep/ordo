#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/allow_rules.py (list, add, remove) and its crash cleanup through
# start_check.py. Free: temp folder per case, no network, no model, no Claude session.
# Seam: script argv + HOME + a project folder -> stdout, stderr, exit code and the files left behind. It catches
# file-handling bugs (rules written and removed, record first, symlinks refused); it misses whether Claude Code's real
# permission matching lets the run work (T3e live run).
# HOME points at a temp folder, so the real ~/.config is never touched. Set ALLOW_RULES=<path> to test another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
skill=$root/plugins/ordo/skills/projectrun
A=${ALLOW_RULES:-$skill/allow_rules.py}
SC=$skill/start_check.py
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/allow-rules-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null
    rm -rf "$work"
  fi
}
trap cleanup EXIT
[ "$(uname -s)" != Linux ] || unset TMPDIR  # sandbox.py refuses a TMPDIR that holds the home folder, which lies in $work

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }
command -v git >/dev/null || { echo "git is required" >&2; exit 2; }
command -v shasum >/dev/null || { echo "shasum is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

export HOME=$work/home
unset CLAUDE_CONFIG_DIR XDG_CONFIG_HOME GIT_CONFIG_GLOBAL
RUN=docs/projectruns/2026-12-20-shop
PP=docs/plans/2026-12-20-shop.md
n=0
P=
# project: a fresh repository with a run folder and an approved project plan, which add reads for the sandbox settings
# (sets P, its physical path) and an empty HOME
project() {
  n=$((n + 1)); mkdir -p "$work/p$n/docs/plans"; P=$(cd "$work/p$n" && pwd -P)
  git init -q -b main "$P" || { echo "git init failed" >&2; exit 2; }
  printf '# Plan: shop\n\nTarget branch: main\n\n## Changes after the panel\napproved\n' > "$P/$PP"
  python3 -I "$skill/run_index.py" init "$P/$RUN" "$PP" search docs/specs/s.md docs/plans/s.md || { echo "run_index init failed" >&2; exit 2; }
  git -C "$P" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init && git -C "$P" switch -q -c projectrun/2026-12-20-shop || { echo "git commit failed" >&2; exit 2; }
  rm -rf "${work:?}/home"; mkdir -p "$HOME"; set_file=$P/.claude/settings.local.json
}
# rec <project>: the record path, keyed by the SHA-256 of the physical root path (independent of the script)
rec() { echo "$HOME/.config/ordo/projectrun-allow/$(printf '%s' "$1" | shasum -a 256 | cut -c1-16).json"; }
# box <project>: the run's sandbox settings file, with the same key
box() { echo "$HOME/.config/ordo/projectrun-sandbox/$(basename "$(rec "$1")")"; }
# ar <args...>: run allow_rules.py; sets rc, out, err
ar() { python3 -I "$A" "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
# allow_of <file>: the permissions.allow entries, one per line
allow_of() { python3 -I -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))["permissions"]["allow"]))' "$1"; }
# deny_of <file>: the permissions.deny entries, one per line
deny_of() { python3 -I -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))["permissions"]["deny"]))' "$1"; }
# rules_of <record> [key]: the recorded rules (key rules, or deny), one per line
rules_of() { python3 -I -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))[sys.argv[2]]))' "$1" "${2:-rules}"; }

# ---------------------------------------------------------------- add on a project with no local settings
project; ar add "$P" "$P/$RUN"
[ "$rc" = 0 ] && ok "add: exit 0" || bad "add: exit (rc=$rc err=[$err])"
allow=$(allow_of "$set_file" 2>/dev/null)
for r in "Edit(/$P/**)" "Bash(git commit:*)" "Bash(git merge --no-ff:*)" "Bash(python3 -I $skill/decision_log.py:*)" \
  "Bash(python3 -I $skill/run_files.py:*)" "Bash(python3 -I $skill/audit.py session:*)" \
  "Bash(python3 -I $skill/allow_rules.py remove $P)" "Bash(python3 -I $skill/sandbox.py verify $P)" "Bash(python3 -I $skill/sandbox.py appeared $P)" \
  "Bash(python3 -I $skill/land.py task $P/$RUN:*)" "Bash(python3 -I $skill/land.py prepare $P/$RUN:*)" \
  "Bash(python3 -I $skill/land.py finish $P/$RUN:*)" "Bash(python3 -I $skill/land.py run $P/$RUN:*)" \
  "Bash(git switch:*)" "Bash(git merge --abort)" "Bash(git worktree list)" "Agent" "Skill" "ToolSearch" "PushNotification"; do
  grep -qxF -- "$r" <<<"$allow" && ok "add: writes $r" || bad "add: no $r in [$allow]"
done
for r in 'Bash(git -c core.pager=less' 'Bash(git -c core.pager=cat commit' 'Bash(git -c core.pager=cat add' 'Bash(git -c alias' 'Bash(git ls-files --exclude' 'Bash(git push' 'Write(' 'Bash(git rebase' 'Bash(git tag' 'Bash(git branch -D' 'Bash(git branch -m' 'Bash(git branch:' 'Bash(git show --output' "allow_rules.py add" \
  'git worktree add' 'git worktree remove' 'git worktree:' 'sandbox.py write' 'sandbox.py remove' 'sandbox.py list' "land.py:*" "land.py $P" 'trial'; do
  grep -qF -- "$r" <<<"$allow" && bad "add: writes a rule with $r" || ok "add: no rule with $r"
done
# read-only forms (spec AC49): dontAsk denies a call no rule covers, so each form the guard lets through has a rule; the add-ons
# of the user (every skill and agent reads them first) are read by an absolute path outside the project
for r in "Read(/$HOME/.claude/ordo/addons/**)" 'Bash(git branch --show-current)' 'Bash(git branch)' 'Bash(git branch --list:*)' \
  'Bash(git show:*)' 'Bash(git grep:*)' 'Bash(git rev-parse:*)' 'Bash(git ls-files:*)' \
  'Bash(git -c core.pager=cat diff:*)' 'Bash(git -c core.pager=cat log:*)' 'Bash(git -c core.pager=cat status:*)' \
  'Bash(git -c core.pager=cat show:*)' 'Bash(git -c core.pager=cat grep:*)' 'Bash(git -c core.pager=cat rev-parse:*)' \
  'Bash(git -c core.pager=cat ls-files:*)' 'Bash(git -c core.pager=cat branch --show-current)' \
  'Bash(git -c core.pager=cat branch)' 'Bash(git -c core.pager=cat branch --list:*)'; do
  grep -qxF -- "$r" <<<"$allow" && ok "add: writes $r" || bad "add: no $r in [$allow]"
done
eq_rules=$(rules_of "$(rec "$P")" 2>/dev/null)
[ -n "$eq_rules" ] && [ "$eq_rules" = "$allow" ] && ok "add: the record lists exactly the rules added" || bad "add: record [$eq_rules] vs allow [$allow]"
# no path deny rules (spec AC7, AC48): a settings deny rule refuses an edit with no hook, so it would leave no audit
# line; the guard hook denies those edits in the run instead
python3 -I -c 'import json,sys; sys.exit("deny" in json.load(open(sys.argv[1]))["permissions"])' "$set_file" && ok "add: writes no deny rule (no permissions.deny made)" || bad "add: deny rules written [$(cat "$set_file")]"
[ "$(rules_of "$(rec "$P")" deny 2>/dev/null)" = "" ] && ok "add: the record lists no deny rule" || bad "add: deny record [$(cat "$(rec "$P")")]"
! grep -q '^added deny:' <<<"$out" && ok "add: prints no added deny line" || bad "add: output [$out]"

# ---------------------------------------------------------------- add keeps an existing file; remove; crash cleanup
# settings_fixture: a settings.local.json in Claude Code's 2-space layout, with one run rule already allowed by the user
settings_fixture() {
  mkdir -p "$P/.claude"
  cat > "$P/.claude/settings.local.json" <<'JSON'
{
  "permissions": {
    "allow": [
      "Bash(npm test:*)",
      "Bash(git commit:*)"
    ],
    "deny": [
      "Bash(git push:*)"
    ]
  },
  "env": {
    "NAME": "café"
  }
}
JSON
  chmod 640 "$P/.claude/settings.local.json"
  cp "$P/.claude/settings.local.json" "$work/before.json"
}
project; settings_fixture; ar add "$P" "$P/$RUN"
d=$(diff "$work/before.json" "$set_file")
[ "$rc" = 0 ] && [ "$(grep -c '^<' <<<"$d")" = 2 ] && grep -q '^< *"Bash(git commit:\*)"$' <<<"$d" && grep -q '^> *"Bash(git commit:\*)",$' <<<"$d" &&
  grep -q '^< *"NAME": "café"$' <<<"$d" && grep -q '^> *"NAME": "café",$' <<<"$d" && grep -q '^> *"ORDO_PROJECTRUN": ' <<<"$d" &&
  ! grep -q 'git push' <<<"$d" &&
  ok "add: an existing 2-space file keeps every line (a comma moves to the new allow entries and env key, the marker follows; the deny list is untouched)" || bad "add: existing file changed (rc=$rc) [$d]"
python3 -I - "$set_file" "$P/$RUN" <<'PY' && ok "add: other keys, deny and the user's own entries stay, run rules follow them" || bad "add: wrong result [$(cat "$set_file")]"
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
assert d["env"] == {"NAME": "café", "ORDO_PROJECTRUN": sys.argv[2]} and d["permissions"]["deny"][0] == "Bash(git push:*)", d
assert d["permissions"]["allow"][:2] == ["Bash(npm test:*)", "Bash(git commit:*)"], d
assert d["permissions"]["allow"].count("Bash(git commit:*)") == 1, d
PY
[ "$(stat -c %a "$set_file" 2>/dev/null || stat -f %Lp "$set_file")" = 640 ] && ok "add: the file mode is kept" || bad "add: mode changed"
grep -qxF 'Bash(git commit:*)' <<<"$(rules_of "$(rec "$P")")" && bad "add: the record lists a rule the user already had" || ok "add: a rule the user already had is not recorded"
grep -qxF 'added: Bash(git add:*)' <<<"$out" && ! grep -qF 'added: Bash(git commit:*)' <<<"$out" && ok "add: prints each rule it added, only those" || bad "add: output [$out]"

ar remove "$P"
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$set_file" && [ ! -e "$(rec "$P")" ] &&
  ok "remove: the file is back byte for byte, the user's own git commit rule stays, the record is gone" || bad "remove (rc=$rc err=[$err]) [$(diff "$work/before.json" "$set_file")]"
grep -qxF 'removed: Bash(git add:*)' <<<"$out" && ok "remove: names each removed rule" || bad "remove: output [$out]"

# a crashed run: add, never remove; the next start's cleanup (start_check.py, Start step 1) takes the rules out
project; settings_fixture; ar add "$P" "$P/$RUN"
python3 -I "$SC" cleanup "$P" >"$work/out" 2>"$work/err"; rc=$?
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$set_file" && [ ! -e "$(rec "$P")" ] &&
  ok "crash: start_check.py cleanup removes a crashed run's rules, the file is back byte for byte" || bad "crash cleanup (rc=$rc err=[$(cat "$work/err")])"
project; ar add "$P" "$P/$RUN"; python3 -I "$SC" cleanup "$P" >/dev/null 2>&1
[ "$(allow_of "$set_file")" = "" ] && [ "$(deny_of "$set_file")" = "" ] && ok "crash: a settings file the run made is left with empty allow and deny lists" || bad "crash: rules left [$(allow_of "$set_file")] [$(deny_of "$set_file")]"
# a deny rule the user already had is not recorded and stays after remove
project; mkdir -p "$P/.claude"; printf '{"permissions": {"deny": ["Edit(/%s/.git/**)"]}}\n' "$P" > "$set_file"; cp "$set_file" "$work/before.json"
ar add "$P" "$P/$RUN"
[ "$(deny_of "$set_file" | grep -cxF "Edit(/$P/.git/**)")" = 1 ] && ! grep -qxF "Edit(/$P/.git/**)" <<<"$(rules_of "$(rec "$P")" deny)" &&
  ok "add: a deny rule the user already had is kept once and not recorded" || bad "add: user deny rule [$(deny_of "$set_file")]"
ar remove "$P"
[ "$(deny_of "$set_file")" = "Edit(/$P/.git/**)" ] && [ "$(allow_of "$set_file")" = "" ] && ok "remove: the user's own deny rule stays" || bad "remove: user deny rule [$(cat "$set_file")]"
# a record an earlier version wrote, with deny rules in it: remove and cleanup still take those deny rules out, and
# keep the user's own
for how in remove cleanup; do
  project; mkdir -p "$P/.claude" "$(dirname "$(rec "$P")")"
  printf '{"permissions": {"allow": ["Bash(git add:*)"], "deny": ["Edit(/%s/.git/**)", "Edit(/%s/CLAUDE.md)", "Bash(rm:*)"]}}\n' "$P" "$P" > "$set_file"
  printf '{"rules": ["Bash(git add:*)"], "deny": ["Edit(/%s/.git/**)", "Edit(/%s/CLAUDE.md)"]}\n' "$P" "$P" > "$(rec "$P")"
  if [ $how = remove ]; then ar remove "$P"; else python3 -I "$SC" cleanup "$P" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); fi
  [ "$rc" = 0 ] && [ "$(deny_of "$set_file")" = "Bash(rm:*)" ] && [ "$(allow_of "$set_file")" = "" ] && [ ! -e "$(rec "$P")" ] &&
    grep -qxF "removed deny: Edit(/$P/CLAUDE.md)" <<<"$out" && ok "$how: an earlier version's recorded deny rules are removed, named, the user's own stays" || bad "$how: old deny record (rc=$rc) [$out] [$(cat "$set_file")]"
done

# ---------------------------------------------------------------- record first; failures change nothing
# unchanged <name>: exit 1, settings.local.json as before (or still absent), no record
unchanged() {
  local same=no
  if [ -e "$work/before.json" ]; then cmp -s "$work/before.json" "${2:-$set_file}" && same=yes; else [ ! -e "$set_file" ] && same=yes; fi
  [ "$rc" = 1 ] && [ "$same" = yes ] && [ ! -e "$(rec "$P")" ] && [ ! -e "$(box "$P")" ] && [ -n "$err" ] && ok "$1" || bad "$1 (rc=$rc same=$same err=[$err])"
}
# the record cannot be written (its folder is a file): the settings are never touched, so the record comes first
project; settings_fixture; mkdir -p "$HOME/.config/ordo"; : > "$HOME/.config/ordo/projectrun-allow"; ar add "$P" "$P/$RUN"
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$set_file" && [ ! -e "$(box "$P")" ] && [ ! -e "$P/.claude/skills" ] && ok "add: no record written means no rule written (record first), and no sandbox settings or folder stay" || bad "add: record failure (rc=$rc)"
# the settings write fails after the record: the record is taken back
project; settings_fixture; chmod 500 "$P/.claude"; ar add "$P" "$P/$RUN"; chmod 700 "$P/.claude"
unchanged "add: a .claude/skills that cannot be made exits 1 and changes nothing"
project; settings_fixture; mkdir "$P/.claude/skills"; chmod 500 "$P/.claude"; ar add "$P" "$P/$RUN"; chmod 700 "$P/.claude"
unchanged "add: a failed settings write exits 1, changes nothing and leaves no record and no sandbox settings"
[ -z "$(find "$HOME/.config" -type f)" ] && [ -z "$out" ] && [ -d "$P/.claude/skills" ] && ok "add: after that failure no file is left in ~/.config, nothing is claimed, the user's folder stays" || bad "add: left [$(find "$HOME/.config" -type f)] [$out]"
# the last step fails, with the rules and the marker already in: the launch record's place is a folder that is not empty
project; settings_fixture; launch=$(box "$P"); launch=${launch%.json}.launch.json; mkdir -p "$launch/x"; ar add "$P" "$P/$RUN"
grep -q 'cannot write the launch record' <<<"$err" && [ -z "$(find "$HOME/.config" -type f)" ] &&
  unchanged "add: a launch record that cannot be written exits 1 and takes rules, marker, record and sandbox settings back" || bad "add: launch record (rc=$rc err=[$err]) left [$(find "$HOME/.config" -type f)]"
project; settings_fixture; mv "$set_file" "$work/real.json"; ln -s "$work/real.json" "$set_file"; cp "$work/real.json" "$work/before.json"
ar add "$P" "$P/$RUN"
[ -L "$set_file" ] && unchanged "add: a symlinked settings.local.json is not followed" "$work/real.json" || bad "add: symlink replaced"
project; mkdir -p "$work/elsewhere$n"; ln -s "$work/elsewhere$n" "$P/.claude"; rm -f "$work/before.json"; ar add "$P" "$P/$RUN"
[ -z "$(ls -A "$work/elsewhere$n")" ] && unchanged "add: a symlinked .claude folder is refused" || bad "add: wrote through a symlinked .claude"
project; settings_fixture; mkdir -p "$(dirname "$(rec "$P")")"; printf '{"rules": ["Bash(git add:*)"]}\n' > "$(rec "$P")"; ar add "$P" "$P/$RUN"
[ "$rc" = 1 ] && cmp -s "$work/before.json" "$set_file" && grep -q 'Bash(git add' "$(rec "$P")" && grep -q 'cleanup' <<<"$err" &&
  ok "add: an earlier run's record is kept, nothing added, cleanup named" || bad "add: existing record (rc=$rc err=[$err])"
project; mkdir -p "$P/.claude"; printf '{"permissions": {"allow": [' > "$set_file"; cp "$set_file" "$work/before.json"; ar add "$P" "$P/$RUN"
unchanged "add: a malformed settings.local.json exits 1 and changes nothing"
project; mkdir -p "$P/.claude"; printf '{"permissions": {"allow": "Bash(x)"}}\n' > "$set_file"; cp "$set_file" "$work/before.json"; ar add "$P" "$P/$RUN"
unchanged "add: permissions.allow that is not a list exits 1"
project; mkdir -p "$P/.claude"; printf '{"permissions": {"deny": "Bash(x)"}}\n' > "$set_file"; cp "$set_file" "$work/before.json"; ar add "$P" "$P/$RUN"
unchanged "add: permissions.deny that is not a list exits 1"
project; mkdir -p "$P/.claude"; printf '[]\n' > "$set_file"; cp "$set_file" "$work/before.json"; ar add "$P" "$P/$RUN"
unchanged "add: a top level that is not an object exits 1"
rm -f "$work/before.json"
project; HOME=relative/home python3 -I "$A" add "$P" "$P/$RUN" >"$work/out" 2>"$work/err"; rc=$?; err=$(cat "$work/err")
unchanged "add: a relative HOME exits 1"

# ---------------------------------------------------------------- the sandbox settings file goes in and out with the rules
project; ar add "$P" "$P/$RUN"
[ "$rc" = 0 ] && grep -qxF "sandbox: $(box "$P")" <<<"$out" && [ -d "$P/.claude/skills" ] && [ -z "$(ls -A "$P/.claude/skills")" ] &&
  python3 -I -c 'import json, sys; b = json.load(open(sys.argv[1]))["sandbox"]; sys.exit(not (b["enabled"] is True and b["allowUnsandboxedCommands"] is False and b["excludedCommands"] == [sys.argv[2]]))' \
    "$(box "$P")" "python3 -I $skill/allow_rules.py remove $P" && ok "sandbox: add writes the settings file, prints its path, makes .claude/skills" || bad "sandbox: add (rc=$rc out=[$out] err=[$err])"
[ -e "$(dirname "$(box "$P")")/$(basename "$(box "$P")" .json).launch.json" ] && ok "sandbox: add stores the launch record" || bad "sandbox: no launch record"
python3 -I "$skill/sandbox.py" appeared "$P" > "$work/out"; [ "$(cat "$work/out")" = "appeared: none" ] && ok "sandbox: what add itself makes has not appeared" || bad "sandbox: appeared [$(cat "$work/out")]"
ar remove "$P"
[ "$rc" = 0 ] && [ ! -e "$(box "$P")" ] && grep -qxF "removed sandbox settings: $(box "$P")" <<<"$out" && grep -q '^cleanup: ' <<<"$(tail -n 1 <<<"$out")" &&
  ok "sandbox: remove takes the settings file out with the rules and names it" || bad "sandbox: remove (rc=$rc out=[$out] err=[$err])"
ar remove "$P"; [ "$rc" = 0 ] && ! grep -q 'removed' <<<"$out" && ok "sandbox: a second remove finds nothing (near miss)" || bad "sandbox: second remove (rc=$rc out=[$out])"
for how in remove cleanup; do
  if [ $how = remove ]; then tool=$A; else tool=$SC; fi
  project; ar add "$P" "$P/$RUN"; rm "$(rec "$P")"; python3 -I "$tool" $how "$P" >"$work/out" 2>&1; rc=$?
  [ "$rc" = 0 ] && [ ! -e "$(box "$P")" ] && grep -qxF "removed sandbox settings: $(box "$P")" "$work/out" && ok "sandbox: $how, only the settings file left: it goes" || bad "sandbox: $how without a record (rc=$rc [$(cat "$work/out")])"
  project; ar add "$P" "$P/$RUN"; rm "$(box "$P")"; python3 -I "$tool" $how "$P" >"$work/out" 2>&1; rc=$?
  [ "$rc" = 0 ] && [ ! -e "$(rec "$P")" ] && [ "$(allow_of "$set_file")" = "" ] && ! grep -q 'sandbox settings' "$work/out" && ok "sandbox: $how, only the rules left: they go" || bad "sandbox: $how without settings (rc=$rc [$(cat "$work/out")])"
  project; ar add "$P" "$P/$RUN"; printf '{' > "$set_file"; python3 -I "$tool" $how "$P" >"$work/out" 2>&1; rc=$?
  [ "$rc" = 1 ] && [ -e "$(rec "$P")" ] && [ -e "$(box "$P")" ] && ok "sandbox: $how that cannot take the rules out leaves both for the next one" || bad "sandbox: $how with broken settings (rc=$rc [$(cat "$work/out")])"
  project; ar add "$P" "$P/$RUN"; rm "$(box "$P")"; mkdir "$(box "$P")"; python3 -I "$tool" $how "$P" >"$work/out" 2>&1; rc=$?
  [ "$rc" = 1 ] && [ "$(allow_of "$set_file")" = "" ] && grep -q '^cleanup: cannot remove .*projectrun-sandbox' "$work/out" && ok "sandbox: $how that cannot delete the settings file exits 1 and says so" || bad "sandbox: $how undeletable (rc=$rc [$(cat "$work/out")])"
done
# what sandbox.py refuses, add refuses, and nothing stays
project; printf 'Sandbox network: *\n' >> "$P/$PP"; ar add "$P" "$P/$RUN"
[ "$rc" = 2 ] && grep -q '^refused: .*every website' <<<"$out" && [ ! -e "$HOME/.config" ] && [ ! -e "$P/.claude" ] && ok "sandbox: add refuses what sandbox.py refuses and writes nothing" || bad "sandbox: refusal (rc=$rc out=[$out] err=[$err])"
# the root must have left the target branch by now, or land.py could not move it; nothing is written before that is known
# not_yet <name> <regex>: exit 2, that refusal, nothing written
not_yet() { [ "$rc" = 2 ] && grep -qE -- "^refused: $2" <<<"$out" && [ ! -e "$HOME/.config" ] && [ ! -e "$P/.claude" ] && ok "$1" || bad "$1 (rc=$rc out=[$out] err=[$err])"; }
project; git -C "$P" switch -q main; ar add "$P" "$P/$RUN"
not_yet "target: add refuses while the project folder is on the target branch, with the switch to make" "target branch checked out: main in $P: git switch -c projectrun/2026-12-20-shop main, or git switch projectrun/2026-12-20-shop when it exists\$"
git -C "$P" switch -q projectrun/2026-12-20-shop; ar add "$P" "$P/$RUN"; [ "$rc" = 0 ] && ok "target: on the run branch it passes (near miss)" || bad "target: run branch (rc=$rc out=[$out] err=[$err])"
project; git -C "$P" worktree add -q "$work/wt$n" main; ar add "$P" "$P/$RUN"; not_yet "target: add refuses while another worktree has the target branch" "target branch checked out: main in .*/wt$n: git -C "
project; sed -i.bak '/^Target branch/d' "$P/$PP"; ar add "$P" "$P/$RUN"; not_yet "target: add refuses a plan without a target branch" 'no target branch'
project; git -C "$P" branch -q -D main; ar add "$P" "$P/$RUN"; not_yet "target: add refuses a target branch that is not there" 'git: no branch main'
# a launch that fails keeps the record of the launch before it, so list still shows what changed since that one
project; ar add "$P" "$P/$RUN"; ar remove "$P"; printf 'Sandbox network: pypi.org\n' >> "$P/$PP"; chmod 500 "$P/.claude"; ar add "$P" "$P/$RUN"; chmod 700 "$P/.claude"
[ "$rc" = 1 ] && [ ! -e "$(box "$P")" ] && python3 -I "$skill/sandbox.py" list "$P" "$P/$RUN" | grep -qx 'changed since the last launch: network: none -> pypi.org' &&
  ok "sandbox: a failed add keeps the last launch's record" || bad "sandbox: failed add and the record (rc=$rc err=[$err])"
project; ln -s nowhere "$P/x"; mkdir "$P/.claude"; ln -s ../nowhere "$P/.claude/skills"; ar add "$P" "$P/$RUN"
[ ! -e "$P/nowhere" ] && unchanged "sandbox: a dangling .claude/skills link exits 1 and changes nothing"

# ---------------------------------------------------------------- --command, paths, list
# cproject: a project with scripts a --command may name: scripts/t.sh, t.py, test-x.sh and ./t.sh (regular files),
# scripts/in.sh (a symlink to t.sh), scripts/out.sh (a symlink to a file outside the project), scripts/d.sh (a folder)
cproject() {
  project; mkdir -p "$P/scripts/d.sh"
  for f in scripts/t.sh scripts/t.py scripts/test-x.sh t.sh; do printf '#!/bin/sh\n' > "$P/$f"; chmod +x "$P/$f"; done
  printf '#!/bin/sh\n' > "$work/outside.sh"
  ln -s t.sh "$P/scripts/in.sh"; ln -s "$work/outside.sh" "$P/scripts/out.sh"
}
# accepted shapes only: a script of the project (a relative path with a slash) run directly or by bash, sh or python3
# with flags from a closed list, and python3 -m unittest or pytest
for c in "./scripts/t.sh" "scripts/t.sh" "scripts/t.sh --fast x=1" "./t.sh" "bash scripts/t.sh" "bash -x scripts/t.sh" \
  "bash -e -u scripts/t.sh arg" "sh scripts/t.sh" "sh -e ./scripts/t.sh" "bash scripts/in.sh" "python3 scripts/t.py" \
  "python3 -I scripts/t.py --fast" "python3 -u -I scripts/t.py" "python3 -m unittest" "python3 -I -m unittest" \
  "python3 -m pytest tests" "python3 -I -m pytest" "python3 -m unittest discover -s tests" \
  "python3 -m pytest tests -q -x --tb=short" "python3 -m pytest -k a -m slow tests/test_a.py::test_x" "python3 -m unittest -v -k x"; do
  cproject; ar list "$P" "$P/$RUN" --command "$c"
  [ "$rc" = 0 ] && grep -qxF "allow: Bash($c:*)" <<<"$out" && ok "list: --command [$c] is accepted" || bad "list: --command [$c] refused (rc=$rc err=[$err])"
done
cproject; ar list "$P" "$P/$RUN" --command "bash scripts/test-x.sh" --command "python3 -m unittest"
grep -qxF 'allow: Bash(bash scripts/test-x.sh:*)' <<<"$out" && grep -qxF 'allow: Bash(python3 -m unittest:*)' <<<"$out" && ! grep -q '^deny:' <<<"$out" && [ "$rc" = 0 ] &&
  ok "list: each --command becomes one Bash rule" || bad "list: commands (rc=$rc out=[$out] err=[$err])"
# a project script by its relative path gets two more forms (spec AC49): the absolute path under the physical root, and
# the same script in any item worktree (<root>/.claude/worktrees/<name>/): a dev runs it by its absolute path
cproject; ar list "$P" "$P/$RUN" --command "./scripts/t.sh" --command "bash -x scripts/test-x.sh" --command "python3 -m unittest" --command "./t.sh"
# A `*` before a trailing `:*` is matched literally by Claude Code (probe 2026-12-21), so the worktree form is two rules:
# the bare script and the script with an argument (` *`).
for r in "Bash(./scripts/t.sh:*)" "Bash($P/scripts/t.sh:*)" "Bash($P/.claude/worktrees/*/scripts/t.sh)" "Bash($P/.claude/worktrees/*/scripts/t.sh *)" \
  "Bash(bash -x scripts/test-x.sh:*)" "Bash(bash -x $P/scripts/test-x.sh:*)" "Bash(bash -x $P/.claude/worktrees/*/scripts/test-x.sh)" \
  "Bash(bash -x $P/.claude/worktrees/*/scripts/test-x.sh *)"; do
  grep -qxF "allow: $r" <<<"$out" && ok "list: --command also gives $r" || bad "list: no $r in [$out]"
done
[ "$(grep -c 'python3 -m unittest' <<<"$out")" = 1 ] && ! grep -qF "$P/python3" <<<"$out" && ok "list: a python3 -m command gets no path form (near miss)" || bad "list: path form of a module command [$out]"
[ "$(grep -c -F "/t.sh" <<<"$out")" = 8 ] && ok "list: ./t.sh gets its path forms too (two worktree rules), nothing twice" || bad "list: t.sh forms [$out]"
ar add "$P" "$P/$RUN" --command "./scripts/t.sh"
grep -qxF "Bash($P/.claude/worktrees/*/scripts/t.sh)" <<<"$(allow_of "$set_file")" && grep -qxF "Bash($P/.claude/worktrees/*/scripts/t.sh *)" <<<"$(allow_of "$set_file")" &&
  ok "add: writes the worktree form too (bare and with an argument)" || bad "add: no worktree form"
# no rule add writes holds a `*` before a trailing `:*` (it would match literally and never fire); every rule checked
for c in "./scripts/t.sh" "scripts/t.sh --fast" "bash -x scripts/test-x.sh" "python3 -I scripts/t.py" "python3 -m unittest"; do
  cproject; ar add "$P" "$P/$RUN" --command "$c"
  bad_rules=$(allow_of "$set_file" | grep -E '\*.*:\*\)$')
  [ "$rc" = 0 ] && [ -n "$(allow_of "$set_file")" ] && [ -z "$bad_rules" ] && ok "add: [$c] writes no rule with a * before a trailing :*" || bad "add: [$c] mixed * and :* (rc=$rc) [$bad_rules]"
done
# the near miss of that check: the plain rules do end in :* (the pattern is not vacuous)
grep -qE ':\*\)$' <<<"$(allow_of "$set_file")" && ok "add: the check sees trailing :* rules (not vacuous)" || bad "add: no trailing :* rule at all"
# remove after add leaves no run rule, worktree forms included
cproject; settings_fixture; ar add "$P" "$P/$RUN" --command "./scripts/t.sh" --command "bash -x scripts/test-x.sh"
grep -qF 'worktrees/*/scripts/t.sh *)' <<<"$(allow_of "$set_file")" || bad "remove: setup wrote no worktree rule"
ar remove "$P"
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$set_file" && [ ! -e "$(rec "$P")" ] && ! grep -qF 'worktrees' "$set_file" &&
  ok "remove: after add with --command, no run rule is left (worktree forms too)" || bad "remove: rules left (rc=$rc) [$(allow_of "$set_file")]"
# a record an earlier version wrote, with the old worktree form: remove still takes it out
cproject; mkdir -p "$P/.claude" "$(dirname "$(rec "$P")")"
printf '{"permissions": {"allow": ["Bash(git add:*)", "Bash(%s/.claude/worktrees/*/scripts/t.sh:*)"]}}\n' "$P" > "$set_file"
printf '{"rules": ["Bash(git add:*)", "Bash(%s/.claude/worktrees/*/scripts/t.sh:*)"]}\n' "$P" > "$(rec "$P")"
ar remove "$P"
[ "$rc" = 0 ] && [ "$(allow_of "$set_file")" = "" ] && [ ! -e "$(rec "$P")" ] && ok "remove: an earlier version's old-form worktree rule is still removed" || bad "remove: old-form record (rc=$rc) [$(allow_of "$set_file")]"
cproject; ar list "$P" "$P/$RUN" --command "./scripts/in.sh"
grep -qxF "allow: Bash($P/scripts/in.sh:*)" <<<"$out" && ok "list: the path form names the script as typed, not its symlink target" || bad "list: symlinked script [$out]"
cproject; HOME="$work/home dir" ar list "$P" "$P/$RUN"
[ "$rc" = 2 ] && ok "list: a HOME that is not plain is refused (the Read rule could not match it)" || bad "list: odd HOME (rc=$rc)"
cproject; ar list "$P" "$P/$RUN"
[ ! -e "$P/.claude" ] && [ ! -e "$(rec "$P")" ] && ok "list: writes nothing" || bad "list: wrote a file"
ar add "$P" "$P/$RUN" --command "bash scripts/test-x.sh"
[ "$( (allow_of "$set_file" | sed 's/^/allow: /'; deny_of "$set_file" | sed 's/^/deny: /') )" = "$(python3 -I "$A" list "$P" "$P/$RUN" --command "bash scripts/test-x.sh" | grep '^allow: ')" ] &&
  ok "add: writes exactly the rules list prints" || bad "add: differs from list"
# refused: everything else. Review round 1 (inline code), round 2 (the rule ends in an interpreter option), round 3 (a
# leading assignment, other interpreters, module names, wrappers), then near misses of the accepted shapes.
# shellcheck disable=SC2088  # '~/t.sh' is a literal --command value that must be refused, not a path to expand
for c in 'bash -xc x' 'python3 -Ic x' 'node -p x' 'node --eval x' \
  'python3 -I' 'python3 -u' 'python3 -X' 'python3 -m' 'python3 -I -m' 'python3 -' 'bash -x' 'bash -s' 'bash -' 'bash -O' \
  'zsh -f' 'node --inspect' 'node -r' 'perl -M' 'ruby -r' \
  'X=1 claude' 'X=1 sudo' 'X=1 rm' 'X=1 bash' 'PYTHONPATH=. python3' 'X=1 python3 -c' 'X=1 claude -p --dangerously-skip-permissions' \
  'X=1 ./scripts/t.sh' 'X=1 bash scripts/t.sh' 'PYTHONPATH=. python3 -m unittest' \
  python3.12 pypy3 python2 perl5.34 dash ksh fish csh tcsh busybox 'python3.12 scripts/t.py' 'pypy3 scripts/t.py' 'python scripts/t.py' \
  'dash scripts/t.sh' 'zsh scripts/t.sh' 'busybox sh scripts/t.sh' 'node scripts/t.py' 'perl -w scripts/t.sh' 'ruby scripts/t.sh' \
  'python3 -m pip.__main__' 'python3 -m idlelib.idle' 'python3 -m pip install x' 'python3 -m timeit' 'python3 -m unittest.__main__' \
  'python3 -m pytest.x' 'python3 -m pytest --basetemp=/x' 'python3 -m pytest tests --junitxml=x.xml' 'python3 -m pytest -p evil' \
  'python3 -m pytest -c x.ini' 'python3 -m pytest --rootdir=/x' 'python3 -m pytest -k' 'python3 -m unittest --bogus' 'python3 -m unittest -s' \
  'python3 -m -I unittest' 'python3 -I -m cProfile scripts/t.py' 'python3 -m http.server' 'bash -m unittest' \
  caffeinate stdbuf doas 'builtin eval' 'caffeinate ./scripts/t.sh' 'stdbuf -o0 bash scripts/t.sh' 'doas bash scripts/t.sh' \
  'command bash scripts/t.sh' 'exec scripts/t.sh' 'nice scripts/t.sh' 'timeout 5 scripts/t.sh' 'xargs scripts/t.sh' \
  't.sh' 'bash t.sh' 'python3 t.sh' 'scripts/missing.sh' 'bash scripts/missing.sh' 'scripts/d.sh' 'bash scripts/d.sh' scripts scripts/ \
  'scripts/out.sh' 'bash scripts/out.sh' 'python3 scripts/out.sh' '../outside.sh' 'scripts/../../outside.sh' 'bash scripts/../t.sh' \
  "$work/outside.sh" "bash $P/scripts/t.sh" '/bin/sh' '/bin/bash scripts/t.sh' './bash scripts/t.sh' '~/t.sh' '-x/t.sh' \
  'bash -xe scripts/t.sh' 'bash -c scripts/t.sh' 'bash -x -c scripts/t.sh' 'bash -i scripts/t.sh' 'bash -- scripts/t.sh' \
  'bash -o scripts/t.sh' 'bash --rcfile scripts/t.sh' 'bash -O extglob scripts/t.sh' 'bash scripts/t.sh/x' 'sh -s scripts/t.sh' \
  'python3 -B scripts/t.py' 'python3 -X importtime scripts/t.py' 'python3 -Iu scripts/t.py' 'python3 -c scripts/t.py' \
  'python3 -I -c x' 'python3 - scripts/t.py' \
  git 'git push' 'claude -p x' bash sh python3 'bash -c x' 'python3 -c x' 'node --eval=x' 'perl -E x' 'ruby -e x' 'sh -ec x' \
  make 'make test' 'npm test' pytest 'sudo make' 'env X=1 make' 'env bash scripts/t.sh' 'rm -rf build' \
  './scripts/t.sh; git push' './scripts/t.sh && git push' './scripts/t.sh | sh' './scripts/t.sh $(x)' './scripts/t.sh "x"' \
  './scripts/t.sh *' ' ./scripts/t.sh' './scripts/t.sh  x' "./scripts/t.sh
x"; do
  cproject; ar list "$P" "$P/$RUN" --command "$c"
  [ "$rc" = 2 ] && [ -z "$out" ] && ok "list: --command [$c] is refused" || bad "list: --command [$c] (rc=$rc out=[$out])"
done
cproject; ar add "$P" "$P/$RUN" --command './scripts/t.sh; git push'
[ "$rc" = 2 ] && [ ! -e "$P/.claude" ] && [ ! -e "$(rec "$P")" ] && ok "add: a refused --command writes nothing" || bad "add: refused command wrote (rc=$rc)"
project; mkdir -p "$work/q$n/a b/$RUN"; ar list "$work/q$n/a b" "$work/q$n/a b/$RUN"
[ "$rc" = 2 ] && ok "list: a project root with a space is refused (a rule could not match it)" || bad "list: space in root (rc=$rc)"
project; mkdir -p "$P/docs/other/2026-12-20-shop"; ar list "$P" "$P/docs/other/2026-12-20-shop"
[ "$rc" = 2 ] && ok "list: a run folder outside docs/projectruns is refused" || bad "list: run folder outside (rc=$rc)"
project; ar list "$P" "$P/docs/projectruns/2026-12-21-none"
[ "$rc" = 2 ] && ok "list: a run folder that does not exist is refused" || bad "list: missing run folder (rc=$rc)"
project; ar list "$P" "$P/$RUN" --command
[ "$rc" = 2 ] && ok "list: --command without a value is a usage error" || bad "list: bare --command (rc=$rc)"

# ---------------------------------------------------------------- list: the user's own allow rules (read only)
# The three settings files hold allow rules of the user's own; list names each once as `existing:`, prints nothing else
# from those files, changes none of them, and leaves out the rules the run itself recorded.
project; settings_fixture; mkdir -p "$HOME/.claude"
printf '{"permissions": {"allow": ["Bash(npm:*)", "Bash(git commit:*)", 7], "deny": ["Read(~/.ssh/**)"]}, "env": {"API_TOKEN": "home-s3cret"}}\n' > "$HOME/.claude/settings.json"
printf '{"permissions": {"allow": ["Bash(make:*)"], "ask": ["Bash(curl:*)"]}, "apiKeyHelper": "proj-s3cret"}\n' > "$P/.claude/settings.json"
before=$(cat "$HOME/.claude/settings.json" "$P/.claude/settings.json" "$set_file" | shasum -a 256)
ar list "$P" "$P/$RUN"
[ "$rc" = 0 ] && [ "$(grep '^existing: ' <<<"$out")" = "existing: Bash(npm:*)
existing: Bash(git commit:*)
existing: Bash(make:*)
existing: Bash(npm test:*)" ] && ok "list: names the allow rules of the user's, the project's and the local settings, each once" || bad "list: existing (rc=$rc) [$out] [$err]"
grep -qE 's3cret|ssh|curl|café|git push' <<<"$out$err" && bad "list: prints something else from a settings file [$out]" || ok "list: prints only the allow entries of the settings files"
[ "$(cat "$HOME/.claude/settings.json" "$P/.claude/settings.json" "$set_file" | shasum -a 256)" = "$before" ] && [ ! -e "$(rec "$P")" ] &&
  ok "list: the settings files are unchanged" || bad "list: a settings file changed"
ar add "$P" "$P/$RUN"; ar list "$P" "$P/$RUN"
[ "$(grep -c '^existing: ' <<<"$out")" = 4 ] && ! grep -qxF 'existing: Bash(git add:*)' <<<"$out" && grep -qxF 'allow: Bash(git add:*)' <<<"$out" &&
  ok "list: after add, the run's own recorded rules are not named as existing" || bad "list: existing after add [$out]"
project; ar list "$P" "$P/$RUN"
[ "$rc" = 0 ] && ! grep -q '^existing' <<<"$out" && ok "list: no settings files, no existing line" || bad "list: existing without files [$out]"
project; mkdir -p "$HOME/.claude" "$P/.claude"; printf '{"permissions": {"allow": [' > "$HOME/.claude/settings.json"; printf '{"permissions": {"allow": "Bash(x)"}}\n' > "$set_file"
ar list "$P" "$P/$RUN"
[ "$rc" = 0 ] && grep -qxF "existing: cannot read $HOME/.claude/settings.json" <<<"$out" && grep -qxF "existing: cannot read $set_file" <<<"$out" &&
  ok "list: a settings file that cannot be read is named, not passed over" || bad "list: unreadable settings (rc=$rc) [$out]"

# ---------------------------------------------------------------- the run marker (spec AC7, AC48, assumption 21)
# add writes env.ORDO_PROJECTRUN = <physical root>/<run folder> into the same file in the same edit as the allow rules and
# records it in the same record; remove and cleanup take it out with the rules. The launch sets no env prefix: the
# daemon's spares would carry one to other sessions.
# env_of <file> [key]: env.<key> (default ORDO_PROJECTRUN), "-" when there is none
env_of() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("env", {}).get(sys.argv[2], "-"))' "$1" "${2:-ORDO_PROJECTRUN}"; }
# rec_env <record>: the recorded env.ORDO_PROJECTRUN, "-" when none
rec_env() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("env", {}).get("ORDO_PROJECTRUN", "-"))' "$1"; }
project; ar add "$P" "$P/$RUN"
[ "$rc" = 0 ] && [ "$(env_of "$set_file")" = "$P/$RUN" ] && ok "marker: add writes env.ORDO_PROJECTRUN as the absolute physical run folder" || bad "marker: add (rc=$rc) [$(cat "$set_file")]"
[ "$(rec_env "$(rec "$P")")" = "$P/$RUN" ] && ok "marker: the record holds the marker" || bad "marker: record [$(cat "$(rec "$P")")]"
grep -qxF "added env: ORDO_PROJECTRUN=$P/$RUN" <<<"$out" && ok "marker: add names the marker it wrote" || bad "marker: add output [$out]"
# given the run folder as a relative path from the project, the marker is still absolute
project; (cd "$P" && python3 -I "$A" add . "$RUN" >"$work/out" 2>"$work/err"); rc=$?
[ "$rc" = 0 ] && [ "$(env_of "$set_file")" = "$P/$RUN" ] && ok "marker: a relative run folder gives the same absolute marker" || bad "marker: relative (rc=$rc) [$(cat "$set_file")]"
# other env keys stay, the marker is added after them
project; settings_fixture; ar add "$P" "$P/$RUN"
[ "$(env_of "$set_file" NAME)" = "café" ] && [ "$(env_of "$set_file")" = "$P/$RUN" ] && ok "marker: add keeps the user's other env keys" || bad "marker: other env [$(cat "$set_file")]"
# refused: an ORDO_PROJECTRUN entry already there, whatever its value (a stray one or one of another run)
for v in 'x' "$P/$RUN" ''; do
  project; mkdir -p "$P/.claude"; python3 -I -c 'import json,sys; json.dump({"env": {"ORDO_PROJECTRUN": sys.argv[2], "NAME": "n"}}, open(sys.argv[1], "w"), indent=2)' "$set_file" "$v"
  cp "$set_file" "$work/before.json"; ar add "$P" "$P/$RUN"
  unchanged "marker: add refuses an existing ORDO_PROJECTRUN entry [$v] (exit 1, nothing changed, no record)"
  grep -q 'ORDO_PROJECTRUN' <<<"$err" && ok "marker: the refusal names the entry" || bad "marker: refusal text [$err]"
done
project; mkdir -p "$P/.claude"; printf '{"env": "x"}\n' > "$set_file"; cp "$set_file" "$work/before.json"; ar add "$P" "$P/$RUN"
unchanged "marker: an env that is not an object exits 1 and changes nothing"
rm -f "$work/before.json"
# remove: the marker leaves with the rules, the user's other env keys stay, the file is back byte for byte
project; settings_fixture; ar add "$P" "$P/$RUN"; ar remove "$P"
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$set_file" && [ ! -e "$(rec "$P")" ] && ok "marker: remove takes the marker out, the file with its own env key is back byte for byte" || bad "marker: remove (rc=$rc) [$(diff "$work/before.json" "$set_file")]"
grep -qxF "removed env: ORDO_PROJECTRUN=$P/$RUN" <<<"$out" && ok "marker: remove names the marker it removed" || bad "marker: remove output [$out]"
# an env object the run made and left empty goes too (the file had no env before)
project; ar add "$P" "$P/$RUN"; ar remove "$P"
python3 -I -c 'import json,sys; sys.exit("env" in json.load(open(sys.argv[1])))' "$set_file" && ok "marker: remove drops an env object left empty" || bad "marker: empty env stays [$(cat "$set_file")]"
# near miss: the user changed the value meanwhile: it is not the recorded one, so it stays (the rules still leave)
project; settings_fixture; ar add "$P" "$P/$RUN"
python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); d["env"]["ORDO_PROJECTRUN"]="/other/run"; json.dump(d, open(sys.argv[1], "w"), indent=2)' "$set_file"
ar remove "$P"
[ "$rc" = 0 ] && [ "$(env_of "$set_file")" = "/other/run" ] && [ "$(allow_of "$set_file")" = "Bash(npm test:*)
Bash(git commit:*)" ] && ok "marker: remove leaves a marker whose value is not the recorded one, the rules still leave" || bad "marker: changed value (rc=$rc) [$(cat "$set_file")]"
# a crash: the next start's cleanup removes the marker like the rules
project; settings_fixture; ar add "$P" "$P/$RUN"
python3 -I "$SC" cleanup "$P" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out")
[ "$rc" = 0 ] && cmp -s "$work/before.json" "$set_file" && grep -qxF "removed env: ORDO_PROJECTRUN=$P/$RUN" <<<"$out" && ok "marker: cleanup removes a crashed run's marker and says so" || bad "marker: crash cleanup (rc=$rc) [$out]"
# list shows the marker and writes nothing
cproject; ar list "$P" "$P/$RUN"
grep -qxF "env: ORDO_PROJECTRUN=$P/$RUN" <<<"$out" && [ ! -e "$P/.claude" ] && ok "marker: list shows the marker line and writes nothing" || bad "marker: list [$out]"

echo "test-allow-rules: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
