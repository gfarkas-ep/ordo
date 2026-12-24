#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/land.py and protected.py. Free: temp folder per run, no network, no model.
# Seam: script argv + a real git repository -> stdout, stderr, exit code, the refs and commits left behind, and an
# unchanged root checkout (HEAD, index, working tree). For protected.py: its answers beside those of the guard.
# HOME and git's global and system config point into the temp folder, so the user's own are never read. Every fake
# secret is built from parts at run time and plainly fake. Set LAND=<path> to test another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
skill=$root/plugins/ordo/skills/projectrun
L=${LAND:-$skill/land.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/land-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null || true
    rm -rf "$work"
  fi
}
trap cleanup EXIT

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }
command -v git >/dev/null || { echo "git is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

work=$(cd "$work" && pwd -P)
tmp_root=$(cd "$tmp_root" && pwd -P)
export HOME=$work/home GIT_CONFIG_GLOBAL=$work/gitconfig GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
mkdir -p "$HOME"
printf '[user]\n\tname = Test\n\temail = test@example.invalid\n[init]\n\tdefaultBranch = main\n[merge]\n\tsuppressDest = none\n' > "$GIT_CONFIG_GLOBAL"

# ---------------------------------------------------------------- protected.py: the guard's definition, second copy
# each line: <yes|no> <path>; both copies must give the answer in the table, so a change in one alone goes red
cat > "$work/paths" <<'TABLE'
yes CLAUDE.md
yes claude.md
yes docs/deep/er/CLAUDE.md
yes docs/Claude.MD
yes .mcp.json
yes sub/.mcp.json
yes sub/.MCP.json
yes .claude/settings.json
yes .claude/settings.local.json
yes .claude/settings-old.json
yes sub/.Claude/Settings.JSON
yes .claude/ordo/addons/dev.md
yes .claude/ordo
yes .claude/skills
yes .claude/skills/x/SKILL.md
yes .claude/agents/a.md
yes .claude/hooks/h.py
yes a/b/.claude/hooks/h.py
yes .git
yes .git/config
yes .git/hooks/pre-commit
yes sub/.git
yes sub/.GIT/config
no .claude
no .claude/commands/x.md
no .claude/worktrees/w/a.txt
no .claude/settings.json/x
no .claude/settings.txt
no .claude/sub/settings.json
no .claude/output-styles/x.md
no claude/skills/x
no x.claude/skills/x
no settings.json
no mcp.json
no .mcp.json/x
no .gitignore
no .gitattributes
no .gitmodules
no .github/workflows/ci.yml
no CLAUDE.md.bak
no CLAUDE.md/x
no MY-CLAUDE.md
no AGENTS.md
no src/caf\u00e9/app.py
yes src/caf\u00e9/CLAUDE.md
TABLE
if python3 -I - "$skill" "$root/plugins/ordo/hooks" "$work/paths" >"$work/out" 2>&1 <<'PY'
import sys
sys.dont_write_bytecode = True
sys.path[:0] = sys.argv[1:3]
from guard_run import protected
from protected import is_protected
wrong = n = 0
with open(sys.argv[3], encoding="ascii") as f:
    for line in f:
        want, path = line.rstrip("\n").encode().decode("unicode_escape").split(" ", 1)
        n += 1
        for name, got in (("guard", protected(path)), ("protected.py", is_protected(path))):
            if got is not (want == "yes"):
                wrong += 1
                print("%s says %s for %s" % (name, got, ascii(path)))
sys.exit(1 if wrong or n < 40 else 0)
PY
then ok "protected.py and the guard give the table's answer for every path"
else bad "protected.py and the guard: $(cat "$work/out")"; fi

# ---------------------------------------------------------------- the project: a root checkout on the run branch
NAME=2026-12-20-shop
RB=projectrun/$NAME                 # the run branch
IB=$RB-login                        # the item branch of `login`; its tasks are $IB-t1, $IB-t2
RUN=docs/projectruns/$NAME
base=$work/base
mkdir -p "$base/$RUN" "$base/docs/plans" "$base/src" "$base/lib"
(
  cd "$base" || exit 2
  git init -q .
  printf '# Project run\n\nProject plan: docs/plans/2026-12-20-shop.md\n\n## Status\n\n| item | status | spec | plan |\n|---|---|---|---|\n| login | running | docs/specs/l.md | docs/plans/l.md |\n| search | waiting | docs/specs/s.md | docs/plans/s.md |\n\n## ADRs\n' > "$RUN/index.md"
  printf '# Plan: shop\n\nTarget branch: `main`.\n' > docs/plans/2026-12-20-shop.md
  printf 'one\ntwo\nthree\nfour\nfive\nsix\nseven\n' > src/app.txt
  printf 'lib a\n' > lib/a.txt
  printf 'lib b\n' > lib/b.txt
  printf 'rules\n' > CLAUDE.md
  mkdir -p .claude/skills/x docs/sub
  printf 'skill\n' > .claude/skills/x/SKILL.md
  printf 'sub rules\n' > docs/sub/CLAUDE.md
  printf '/.claude/worktrees/\n' > .gitignore
  git add -A && git commit -qm base
  git branch "$IB" && git branch "$RB-search" && git branch "$IB-t1" && git branch "$IB-t2"
  git switch -qc "$RB"
  printf 'record\n' > "$RUN/parked.md" && git add -A && git commit -qm launch
) || { echo "cannot build the test project" >&2; exit 2; }

n=0
P=
# project: a fresh copy of the project in $P
project() { n=$((n + 1)); P=$work/p$n; cp -R "$base" "$P"; }
# on <branch> <shell line>: run the line in a throwaway worktree on the branch (the run branch: in the root, where it is
# checked out) and commit everything
on() {
  if [ "$1" = "$RB" ]; then (cd "$P" && eval "$2" && git add -A && git commit -qm record) || exit 2; return; fi
  git -C "$P" worktree add -q "$work/wt" "$1" >/dev/null || { echo "worktree add failed" >&2; exit 2; }
  (cd "$work/wt" && eval "$2" && git add -A && { git diff --cached --quiet || git commit -qm "edit $1"; }) ||
    { echo "edit of $1 failed: $2" >&2; exit 2; }
  git -C "$P" worktree remove --force "$work/wt" || exit 2
}
at() { git -C "$P" rev-parse --verify -q "refs/heads/$1"; }
refs() { git -C "$P" for-each-ref --format='%(refname) %(objectname) %(symref)'; }
# rootstate: what must never change in the root checkout: HEAD, the index file's bytes, tracked and untracked files
rootstate() {
  cat "$P/.git/HEAD"; cksum < "$P/.git/index"
  git -C "$P" --no-optional-locks status --porcelain --untracked-files=all --ignored
  git -C "$P" worktree list --porcelain | grep -v '^HEAD ' # an entry of a branch shows that branch's commit
}
front= # a folder put before the PATH for land.py only
# land <args...>: run land.py from the root of $P; sets rc, out, err and refs0 (the refs before), and checks the root
land() {
  refs0=$(refs); root0=$(rootstate)
  (cd "$P" && PATH=$front$PATH python3 -I "$L" "$@") >"$work/out" 2>"$work/err" </dev/null; rc=$?
  out=$(cat "$work/out"); err=$(cat "$work/err")
  [ "$(rootstate)" = "$root0" ] || bad "the root checkout changed: land.py $*"
}
R() { echo "$P/$RUN"; }
# landed <label> <branch> <old hash> <merged hash> <message>: $branch is a merge commit of exactly these two parents
landed() {
  local got; got=$(git -C "$P" log -1 --format='%P|%B' "refs/heads/$2")
  if [ "$rc" = 0 ] && [ -z "$err" ] && [ "$got" = "$3 $4|$5" ] &&
    [ "$(refs | grep -v "^refs/heads/$2 ")" = "$(printf '%s\n' "$refs0" | grep -v "^refs/heads/$2 ")" ]; then ok "$1"
  else bad "$1 (rc=$rc out=[$out] err=[$err] parents|message=[$got])"; fi
}
# refused <label> <the one stdout line>: exit 1 and no ref moved
refused() {
  if [ "$rc" = 1 ] && [ "$out" = "$2" ] && [ -z "$err" ] && [ "$(refs)" = "$refs0" ]; then ok "refused: $1"
  else bad "refused: $1 (rc=$rc out=[$out] err=[$err])"; fi
}
# failed <label> <text in the one stderr line>: exit 2 and no ref moved
failed() {
  case "$rc|$out|$err" in
    "2||land: "*"$2"*) if [ "$(printf '%s\n' "$err" | grep -c '')" = 1 ] && [ "$(refs)" = "$refs0" ]; then ok "exit 2: $1"; return; fi ;;
  esac
  bad "exit 2: $1 (rc=$rc out=[$out] err=[$err])"
}
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

# ---------------------------------------------------------------- task: a task branch into its item branch
project
on "$IB-t1" 'printf "new\n" > src/t1.txt'
old=$(at "$IB"); t1=$(at "$IB-t1")
land task "$(R)" login t1
landed "task: a merge commit with two parents, also where a fast-forward is possible" "$IB" "$old" "$t1" "Merge branch '$IB-t1' into $IB"
is "task: prints the item branch and its new hash" "$out" "merged: $IB $(at "$IB")"
is "task: the task's file is in the item branch" "$(git -C "$P" show "$IB:src/t1.txt")" new
on "$IB-t2" 'printf "zero\none\ntwo\nthree\nfour\nfive\nsix\nseven\n" > src/app.txt'
on "$IB" 'printf "one\ntwo\nthree\nfour\nfive\nsix\nSEVEN\n" > src/app.txt'
old=$(at "$IB"); t2=$(at "$IB-t2")
land task "$(R)" login t2
landed "task: a second task merges into an item branch that moved on" "$IB" "$old" "$t2" "Merge branch '$IB-t2' into $IB"
is "task: both sides' lines are in the merged file" "$(git -C "$P" show "$IB:src/app.txt" | tr '\n' ' ')" "zero one two three four five six SEVEN "
land task "$(R)" login t2
is "task: already merged: exit 0, says so, moves nothing" "$rc|$out|$(refs)" "0|up to date: $IB $(at "$IB")|$refs0"

# ---------------------------------------------------------------- prepare, finish, run: an item's way to the target
project
on "$IB" 'printf "login\n" > src/login.txt; rm lib/b.txt'
on main 'printf "lib A\n" > lib/a.txt'
old=$(at "$IB"); m=$(at main)
land prepare "$(R)" login --target main
landed "prepare: the target merged into the item branch" "$IB" "$old" "$m" "Merge branch 'main' into $IB"
i=$(at "$IB")
is "prepare: prints both hashes" "$out" "prepared: $IB $i target $m"
land prepare "$(R)" login --target main
is "prepare: already contained: exit 0, the same line, moves nothing" "$rc|$out|$(refs)" "0|prepared: $IB $i target $m|$refs0"
git clone -q "$P" "$work/clone" 2>/dev/null
(cd "$work/clone" && git switch -q main && git fetch -q origin "$IB:$IB" && git merge -q --no-ff --no-edit "$IB") >/dev/null 2>&1
land finish "$(R)" login "$i" "$m" --target main
landed "finish: the item branch merged into the target" main "$m" "$i" "Merge branch '$IB' into main"
is "finish: prints the target and the merge hash" "$out" "landed: main $(at main)"
is "finish: message and tree are those of git merge --no-ff" "$(git -C "$P" log -1 --format='%B|%T|%P' main)" "$(git -C "$work/clone" log -1 --format='%B|%T|%P' main)"
is "finish: the target has the item's change and its deletion" "$(git -C "$P" ls-tree -r --name-only main -- lib src | tr '\n' ' ')" "lib/a.txt src/app.txt src/login.txt "
m=$(at main); r=$(at "$RB")
land run "$(R)" --target main
landed "run: the run branch merged into the target" main "$m" "$r" "Merge branch '$RB' into main"
is "run: prints the target and the merge hash" "$out" "landed: main $(at main)"
is "run: the records are on the target" "$(git -C "$P" show "main:$RUN/parked.md")" record

# an item with nothing in it: not `landed`, since the caller lists the commits of a landing
project
land finish "$(R)" search "$(at "$RB-search")" "$(at main)" --target main
is "finish: an item with no commit of its own: exit 0, up to date, moves nothing" "$rc|$out|$(refs)" "0|up to date: main $(at main)|$refs0"

# finish holds only for the state prepare left and the suite ran on
project
on "$IB" 'printf "login\n" > src/login.txt'
land prepare "$(R)" login --target main
i=$(at "$IB"); m=$(at main)
on "$IB" 'printf "more\n" >> src/login.txt'
land finish "$(R)" login "$i" "$m" --target main
refused "finish: the item branch moved after prepare" "moved: $IB is at $(at "$IB"), not at $i"
i=$(at "$IB")
on main 'printf "lib A\n" > lib/a.txt'
land finish "$(R)" login "$i" "$m" --target main
refused "finish: the target moved after prepare" "moved: main is at $(at main), not at $m"
land finish "$(R)" login "$i" "$(at main)" --target main
refused "finish: the item does not contain the target" "not prepared: $IB does not contain main"

# ---------------------------------------------------------------- conflicts
project
on "$IB" 'printf "ours\n" > src/app.txt; printf "ours\n" > lib/a.txt'
on "$IB-t1" 'printf "theirs\n" > src/app.txt; printf "theirs\n" > lib/a.txt; printf "x\n" > lib/c.txt'
on main 'printf "target\n" > src/app.txt'
land task "$(R)" login t1
refused "task: a conflict, every path named" "conflict: lib/a.txt, src/app.txt"
land prepare "$(R)" login --target main
refused "prepare: a conflict with the target" "conflict: src/app.txt"
on "$RB" "printf 'theirs\n' > src/app.txt"
land run "$(R)" --target main
refused "run: a conflict" "conflict: src/app.txt"
project
on "$IB" 'mkdir d; for k in 1 2 3 4; do seq $k 40 > d/f$k; done'
at0=$(at "$IB"); git -C "$P" update-ref "refs/heads/$IB-t1" "$at0"
on "$IB-t1" 'printf "n\n" > d/new.txt'
on "$IB" 'mkdir x y; git mv d/f1 d/f2 x; git mv d/f3 d/f4 y'
land task "$(R)" login t1
refused "task: a conflict git ties to no file (a folder renamed two ways) names the folder" "conflict: d"

# ---------------------------------------------------------------- protected files: finish and run
# item <shell line>: a fresh project whose item branch did that; item_hash and the target's hash go to finish
item() { project; on "$IB" "$1"; }
finish() { land finish "$(R)" login "$(at "$IB")" "$(at main)" --target main; }
item 'printf "more\n" >> CLAUDE.md'; finish
refused "finish: a changed CLAUDE.md" "protected: CLAUDE.md"
item 'mkdir -p a/b; printf "x\n" > a/b/CLAUDE.md; printf "{}\n" > a/.mcp.json; printf "x\n" > a/ok.txt'; finish
refused "finish: added protected files at any depth, all named" "protected: a/.mcp.json, a/b/CLAUDE.md"
item 'git rm -q docs/sub/CLAUDE.md'; finish
refused "finish: a deleted protected file" "protected: docs/sub/CLAUDE.md"
item 'git mv docs/sub/CLAUDE.md docs/sub/notes.md'; finish
refused "finish: a protected file renamed away" "protected: docs/sub/CLAUDE.md"
item 'git mv lib .claude/hooks'; finish
refused "finish: ordinary files renamed to a protected place" "protected: .claude/hooks/a.txt, .claude/hooks/b.txt"
item 'chmod +x CLAUDE.md'; finish
refused "finish: only the mode of a protected file changed" "protected: CLAUDE.md"
item 'mkdir -p sub/.claude; printf "{}\n" > sub/.claude/Settings.Local.JSON; printf "x\n" > sub/claude.MD'; finish
refused "finish: other letter case" "protected: sub/.claude/Settings.Local.JSON, sub/claude.MD"
item 'mkdir -p "$(printf "sub/.claude/\305\277kills")"; printf "x\n" > "$(printf "sub/.claude/\305\277kills/s.md")"'; finish
refused "finish: a letter macOS reads as s (long s)" "$(printf 'protected: sub/.claude/\305\277kills/s.md')"
item 'mkdir -p "$(printf "caf\303\251")"; printf "x\n" > "$(printf "caf\303\251/CLAUDE.md")"'; finish
refused "finish: a non-ASCII folder" "$(printf 'protected: caf\303\251/CLAUDE.md')"
LC_ALL=en_US.ISO8859-1 finish
refused "finish: a non-ASCII folder in a locale that is not UTF-8" "$(printf 'protected: caf\303\251/CLAUDE.md')"
item 'git update-index --add --cacheinfo "100644,$(git hash-object -w src/app.txt),$(printf "z\377/a\nb/CLAUDE.md")"; git commit -qm odd; exit 0'; finish
refused "finish: a line break and a byte that is no UTF-8 stay on the one line" 'protected: z\udcff/a\nb/CLAUDE.md'
item 'rm CLAUDE.md; ln -s src/app.txt CLAUDE.md; ln -s lib sub; ln -s ../src docs/.claude'; finish
refused "finish: symlinks named CLAUDE.md and .claude" "protected: CLAUDE.md, docs/.claude"
item 'git rm -qr .claude; printf "x\n" > .claude'; finish
refused "finish: .claude replaced by a file" "protected: .claude, .claude/skills/x/SKILL.md"
item 'git rm -qr .claude; ln -s lib .claude'; finish
refused "finish: .claude replaced by a symlink" "protected: .claude, .claude/skills/x/SKILL.md"
gitlink='git update-index --add --cacheinfo "160000,$(git rev-parse HEAD),'
item "$gitlink"'v/.claude/skills"; '"$gitlink"'w/.claude"; git commit -qm sub; exit 0'; finish
refused "finish: a submodule at a protected path" "protected: v/.claude/skills, w/.claude"
project
on "$IB" 'printf "more\n" >> CLAUDE.md; mkdir -p new; printf "x\n" > new/CLAUDE.md'
on "$IB" 'printf "rules\n" > CLAUDE.md; rm new/CLAUDE.md; printf "x\n" > new/app.txt; printf "x\n" > .claude/notes.txt; mkdir -p .claude/commands; printf "x\n" > .claude/commands/c.md'
m=$(at main); i=$(at "$IB"); finish
landed "finish: added, changed and then reverted: lands; .claude/commands is not protected" main "$m" "$i" "Merge branch '$IB' into main"
project
on "$RB" 'printf "more\n" >> CLAUDE.md'
land run "$(R)" --target main
refused "run: a protected file on the run branch" "protected: CLAUDE.md"
project
on main 'printf "more\n" >> CLAUDE.md'
old=$(at "$IB"); m=$(at main)
land prepare "$(R)" login --target main
landed "prepare: the target's own change of CLAUDE.md goes into the item" "$IB" "$old" "$m" "Merge branch 'main' into $IB"
i=$(at "$IB"); land finish "$(R)" login "$i" "$m" --target main
is "finish: an item that only took the target's CLAUDE.md has no protected change" "$rc|${out%% *}" "0|landed:"

# protected files that are links: the file a link leads to, on the target or in the result
# linked <target's shell line> <item's shell line>: a project whose target did the first, whose item did the second
linked() { project; on main "$1"; git -C "$P" update-ref "refs/heads/$IB" "$(at main)"; on "$IB" "$2"; finish; }
lands() { is "finish: lands: $1" "$rc|${out%% *}|$err" "0|landed:|"; }
agents='printf "a\n" > AGENTS.md; ln -sf AGENTS.md CLAUDE.md'
linked "$agents" 'printf "b\n" > AGENTS.md'
refused "finish: the file CLAUDE.md links to" "protected: AGENTS.md (CLAUDE.md links to it)"
linked "$agents; printf 'x\n' > NOTES.md" 'printf "b\n" > NOTES.md; printf "b\n" > lib/AGENTS.md'
lands "files beside the one CLAUDE.md links to"
linked "$agents" 'git rm -q AGENTS.md; printf "b\n" > docs/sub/CLAUDE.md'
refused "finish: a linked file deleted, beside a protected one" "protected: AGENTS.md (CLAUDE.md links to it), docs/sub/CLAUDE.md"
linked 'ln -sf later.md CLAUDE.md' 'printf "b\n" > later.md'
refused "finish: a file added where a dangling link leads" "protected: later.md (CLAUDE.md links to it)"
linked 'printf "a\n" > lib/r.md; ln -s lib cur; ln -s cur/r.md mid.md; ln -sf mid.md CLAUDE.md' 'printf "b\n" > lib/r.md'
refused "finish: a chain of links through a linked folder" "protected: lib/r.md (CLAUDE.md links to it)"
linked 'printf "a\n" > lib/r.md; ln -s lib cur; ln -s cur/r.md mid.md; ln -sf mid.md CLAUDE.md' 'ln -sfn src cur; ln -sf lib/r.md mid.md'
refused "finish: links in the middle of the chain changed" "protected: cur (CLAUDE.md links to it), mid.md (CLAUDE.md links to it)"
cfg='git rm -qr .claude; mkdir -p cfg/claude/commands pk/s; printf "{}\n" > cfg/claude/settings.json; printf "x\n" > cfg/claude/commands/c.md; printf "x\n" > pk/s/a.md; ln -s ../../pk cfg/claude/skills; ln -s cfg/claude .claude'
linked "$cfg" 'printf "b\n" > cfg/claude/settings.json; printf "b\n" > cfg/claude/commands/c.md; printf "b\n" > pk/s/new.md'
refused "finish: .claude is a linked folder, with a linked folder in it" "protected: cfg/claude/settings.json (.claude links to it), pk/s/new.md (.claude links to it)"
linked "$cfg" 'printf "b\n" > cfg/claude/commands/c.md; printf "b\n" > cfg/claude/notes.txt; printf "b\n" > cfg/settings.json'
lands "files under a linked .claude that are not protected"
linked 'ln -s ../../lib .claude/skills/lib' 'printf "b\n" > lib/a.txt'
refused "finish: a folder linked into the project skills" "protected: lib/a.txt (.claude/skills/lib links to it)"
linked "printf 'a\n' > AGENTS.md; ln -sf agents.md CLAUDE.md" 'printf "b\n" > AGENTS.md'
refused "finish: a link in other letter case" "protected: AGENTS.md (CLAUDE.md links to it)"
project; own=$P
on main "printf 'a\n' > AGENTS.md; ln -sf '$own/AGENTS.md' CLAUDE.md; ln -sf '../../../$(basename "$own")/src/app.txt' docs/sub/CLAUDE.md"
git -C "$P" update-ref "refs/heads/$IB" main; on "$IB" 'printf "b\n" > AGENTS.md; printf "b\n" > src/app.txt'; finish
refused "finish: a full path, and one out of the repository and back in" "protected: AGENTS.md (CLAUDE.md links to it), src/app.txt (docs/sub/CLAUDE.md links to it)"
linked 'ln -sf /etc/hosts CLAUDE.md; ln -sf ../../../out.md docs/sub/CLAUDE.md; ln -s l2 l1; ln -s l1 l2; mkdir q; ln -s ../l1 q/CLAUDE.md; ln -s . self; ln -s .. q/up' 'printf "b\n" > src/app.txt'
lands "links that leave the repository, loop or lead to a folder above"

# ---------------------------------------------------------------- secrets: read from the merge's tree
aws="AKIA""FAKE0EXAMPLE0000"
gh="ghp""_FAKE0FAKE0FAKE0FAKE0FAKE0FAKE0FAKE0X"
project
on "$IB-t1" "printf 'a\nid $aws\nb\n$gh\n' > src/keys.txt; printf 'ok\n' > src/fine.txt; printf 'x $aws\n' > lib/a.txt"
printf 'the working copy is clean\n' > "$P/lib/a.txt"
land task "$(R)" login t1
refused "task: each secret with its path, line and class, from the tree" "secret: lib/a.txt:1 aws-access-key, src/keys.txt:2 aws-access-key, src/keys.txt:4 github-token"
case $out$err in *"$aws"* | *"$gh"*) bad "the matched text is printed" ;; *) ok "the matched text is not printed" ;; esac
project
on "$IB" "printf 'id $aws\n' > src/keys.txt"; finish
refused "finish: a secret" "secret: src/keys.txt:1 aws-access-key"
project
on main "printf 'id $aws\n' > src/keys.txt"
land prepare "$(R)" login --target main
refused "prepare: a secret that comes from the target" "secret: src/keys.txt:1 aws-access-key"
project
on "$RB" "printf 'id $aws\n' >> $RUN/parked.md"
land run "$(R)" --target main
refused "run: a secret in a run record is refused too" "secret: $RUN/parked.md:2 aws-access-key"
project
on "$IB" "ln -s '$aws' src/link; git mv src/app.txt src/moved.txt; printf '$aws\n' >> src/moved.txt"; finish
refused "finish: a secret in a renamed and edited file and in a symlink's target" "secret: src/link:1 aws-access-key, src/moved.txt:8 aws-access-key"
project
on "$IB-t1" "ln -s lib src/l; printf 'x' > src/app.txt; rm lib/a.txt; : > src/empty; printf 'a\0b\n' > src/bin"
on "$IB" "printf 'id $aws\n' > src/old.txt"
old=$(at "$IB"); t1=$(at "$IB-t1")
land task "$(R)" login t1
landed "task: a file only the receiving branch has is not scanned; empty, binary and deleted files and a symlink pass" "$IB" "$old" "$t1" "Merge branch '$IB-t1' into $IB"
item "$gitlink"'vendor"; git commit -qm sub; exit 0'; finish
refused "finish: a submodule, whose content nobody can read here" "not scanned: vendor (a submodule)"

# a .gitmodules in the root's working copy may tell git to leave a submodule out of a diff
ignored() { printf '[submodule "s"]\n\tpath = %s\n\turl = ./s\n\tignore = all\n' "$1" > "$P/.gitmodules"; }
project
on main 'git rm -qr .claude'
git -C "$P" update-ref "refs/heads/$IB" main
on "$IB" "$gitlink"'.claude/skills"; git commit -qm sub; exit 0'
ignored .claude/skills; finish
refused "finish: a submodule at .claude/skills that .gitmodules says to ignore" "protected: .claude/skills"
project
on main "$gitlink"'vendor"; git commit -qm sub; exit 0'
git -C "$P" update-ref "refs/heads/$IB" main
on "$IB" "$gitlink"'vendor"; git commit -qm bump; exit 0'
ignored vendor; finish
refused "finish: a changed submodule that .gitmodules says to ignore" "not scanned: vendor (a submodule)"

# ---------------------------------------------------------------- branches checked out in a worktree
project
on "$IB" 'printf "x\n" > src/x.txt'
on "$IB-t1" 'printf "y\n" > src/y.txt'
git -C "$P" worktree add -q "$P/.claude/worktrees/helper" "$IB"
land task "$(R)" login t1
refused "task: the item branch is checked out by a helper" "checked out: $IB in $P/.claude/worktrees/helper"
land prepare "$(R)" login --target main
refused "prepare: the item branch is checked out by a helper" "checked out: $IB in $P/.claude/worktrees/helper"
finish
refused "finish: the item branch is checked out by a helper" "checked out: $IB in $P/.claude/worktrees/helper"
git -C "$P/.claude/worktrees/helper" switch -q --detach
chmod a-w "$P/.git/worktrees" "$P/.git/worktrees/helper"
m=$(at main); i=$(at "$IB"); finish
landed "finish: lands after the helper's detach, with .git/worktrees not writable (as in the sandbox)" main "$m" "$i" "Merge branch '$IB' into main"
chmod u+w "$P/.git/worktrees" "$P/.git/worktrees/helper"
git -C "$P" worktree add -q "$work/target wt" main
finish
refused "finish: the target is checked out" "checked out: main in $work/target wt"
land run "$(R)" --target main
refused "run: the target is checked out" "checked out: main in $work/target wt"
git -C "$P/.claude/worktrees/helper" switch -q "$IB-t1"
old=$(at "$IB"); t1=$(at "$IB-t1")
land task "$(R)" login t1
landed "task: the task branch may still be checked out, since it does not move" "$IB" "$old" "$t1" "Merge branch '$IB-t1' into $IB"

project
on "$IB" 'printf "x\n" > src/x.txt'
git -C "$P" worktree add -q "$work/gone" "$IB"
git -C "$P" worktree add -q "$work/kept" main
git -C "$P" worktree lock "$work/kept"
rm -rf "$work/gone" "$work/kept"
finish
refused "finish: a locked worktree counts as checked out though its folder is gone" "checked out: main in $work/kept"
git -C "$P" worktree unlock "$work/kept"
git -C "$P" worktree add -q -f "$work/second" "$IB"
finish
refused "finish: a live worktree counts beside a stale one on the same branch" "checked out: $IB in $work/second"
git -C "$P" worktree remove "$work/second"
m=$(at main); i=$(at "$IB"); finish
landed "finish: worktree entries whose folder is gone do not count" main "$m" "$i" "Merge branch '$IB' into main"

# ---------------------------------------------------------------- exit 2: usage, names, branches, git
project
on "$IB" 'printf "x\n" > src/x.txt'
on "$IB-t1" 'printf "y\n" > src/y.txt'
m=$(at main); i=$(at "$IB")
usage() { local label=$1; shift; land "$@"; failed "$label" "usage: land.py task"; }
usage "no arguments"
usage "an unknown command" merge "$(R)" login
usage "task without a task" task "$(R)" login
usage "prepare with a word too many" prepare "$(R)" login t1 --target main
usage "finish without the target's hash" finish "$(R)" login "$i" --target main
usage "run with an item" run "$(R)" login --target main
usage "prepare without the target" prepare "$(R)" login
usage "finish without the target" finish "$(R)" login "$i" "$m"
usage "run without the target" run "$(R)"
usage "run with a target that is no option" run "$(R)" target main
usage "task with a target" task "$(R)" login t1 --target main
for f in "$RUN" "$P/docs/projectruns/shop" "$P/docs/2026-12-20-shop" "$P/$RUN/../2026-12-20-Shop" "/"; do
  land run "$f" --target main; failed "a run folder that is not one: ${f#"$work"}" "bad run folder"
done
land prepare "$P/docs/projectruns/2026-12-20-other" login --target main; failed "a run folder that does not exist" "run index unreadable"
for w in Login ../login -login 'login
x' "$(printf 'l%064d' 0)" ''; do
  land prepare "$(R)" "$w" --target main; failed "item name [$(printf '%s' "$w" | tr '\n' '|' | cut -c1-12)]" "bad item name"
done
land task "$(R)" login 't1^'; failed "a bad task name" "bad task name"
land finish "$(R)" login-t1 "$(at "$IB-t1")" "$m" --target main; failed "finish: a task branch named as if it were an item" "no item login-t1 in the run index"
land task "$(R)" login t9; failed "a missing task branch" "no branch $IB-t9"
land finish "$(R)" login HEAD "$m" --target main; failed "a hash that is none" "bad commit hash"
land finish "$(R)" login "$i" "$(printf '%s' "$m" | cut -c1-12)" --target main; failed "a short hash" "bad commit hash"
plan=$P/docs/plans/$NAME.md
# plan_target <line>: a script in the run changes the plan's target line in the working copy
plan_target() { sed "s/^Target.*/$1/" "$plan" > "$work/plan" && cp "$work/plan" "$plan"; }
plan_target 'Target branch: main~0'
land run "$(R)" --target 'main~0'; failed "a target that is no branch name" "no branch main~0"
plan_target 'Target branch: other'
changed="target changed: the plan names other, the run was launched for main"
land prepare "$(R)" login --target main; refused "prepare: the plan names another target than the launch" "$changed"
land finish "$(R)" login "$i" "$m" --target main; refused "finish: the plan names another target than the launch" "$changed"
land run "$(R)" --target main; refused "run: the plan names another target than the launch" "$changed"
plan_target 'Target: main'
land run "$(R)" --target main; refused "run: the plan names no target any more" "target changed: the plan names none, the run was launched for main"
rm "$plan"
land finish "$(R)" login "$i" "$m" --target main; refused "finish: the plan is gone" "target changed: the plan names none, the run was launched for main"
land task "$(R)" login t1
is "task needs no target: it merges without the plan" "$rc|${out%% *}" "0|merged:"
project
git -C "$P" branch gone "$IB" && git -C "$P" branch -qD "$IB"
land prepare "$(R)" login --target main; failed "a missing item branch" "no branch $IB"
on main 'printf "x\n" > src/x.txt'
git -C "$P" symbolic-ref "refs/heads/$IB" refs/heads/main
land task "$(R)" login t1; failed "an item branch that is another name for the target" "symbolic ref"
project
mkdir -p "$P/nested/$RUN" "$P/nested/docs/plans"; cp "$P/$RUN/index.md" "$P/nested/$RUN/"; cp "$P/docs/plans/$NAME.md" "$P/nested/docs/plans/"
land run "$P/nested/$RUN" --target main; failed "a root that is not the top of its git repository" "not the top folder of a git repository"
project
on "$IB" 'printf "x\n" > src/x.txt'
: > "$P/.git/refs/heads/main.lock"
finish; failed "the target's ref cannot be written" "git update-ref failed"

# a git of our own in front on the PATH: $1 of the script is a shell line that sees the arguments and may exit
real=$(command -v git)
fakegit() { mkdir -p "$work/bin"; printf '#!/bin/bash\n%s\nexec "%s" "$@"\n' "$1" "$real" > "$work/bin/git"; chmod +x "$work/bin/git"; }
project
on "$IB" 'printf "x\n" > src/x.txt'
m=$(at main); r=$(at "$RB"); i=$(at "$IB")
with() { front=$work/bin:; land finish "$(R)" login "$i" "$m" --target main; front=; }
# shellcheck disable=SC2016 # the line is expanded by the fake git, not here
fakegit '[ "$1" = version ] && { echo "git version 2.37.9 (Apple Git-1)"; exit; }'
with; failed "git older than 2.38" "needs git 2.38 or later"
fakegit 'exit 127'
with; failed "a git that does not work" "git version failed"
# shellcheck disable=SC2016
fakegit '[ "$1" = commit-tree ] && "'"$real"'" update-ref refs/heads/main '"$r"
with
is "refused: the target moved while the merge was built, and stays where it was moved to" "$rc|$out|$err|$(at main)" "1|moved: main is at $r, not at $m||$r"
git -C "$P" update-ref refs/heads/main "$m"
cp -R "$skill" "$work/copy"
sed 's/^TIMEOUT = 60 /TIMEOUT = 1 /' "$skill/land.py" > "$work/copy/land.py"
fakegit '[ "$1" = merge-tree ] && exec sleep 20'
L0=$L; L=$work/copy/land.py; with; failed "a git call that hangs" "git merge-tree took longer than 1 s"
sed 's/^    message = /    raise RuntimeError("planted")\n&/' "$skill/land.py" > "$work/copy/land.py"
finish; failed "a crash" "failed (RuntimeError)"
L=$L0

# ---------------------------------------------------------------- no program of the config runs, no replaced object
project
mark=$work/mark
printf '#!/bin/sh\necho "$0 $*" >> "%s"\nexit 0\n' "$mark" > "$work/prog"; chmod +x "$work/prog"
mkdir -p "$P/.git/hooks"
for h in reference-transaction post-commit pre-commit commit-msg pre-merge-commit post-merge; do cp "$work/prog" "$P/.git/hooks/$h"; done
git -C "$P" update-ref refs/heads/probe main
[ -s "$mark" ] && ok "control: a plain ref update runs the planted hook" || bad "control: the planted hook does not run"
: > "$mark"
printf 'lib/a.txt merge=drv diff=drv filter=drv\n' > "$P/.git/info/attributes"
on "$IB" 'printf "ours\n" > lib/a.txt'
on "$IB-t1" 'printf "theirs\n" > lib/a.txt'
on "$IB-t2" 'printf "t2\n" > src/t2.txt'
c() { git -C "$P" config "$1" "$2"; }
c core.fsmonitor "$work/prog"; c core.pager "$work/prog"; c diff.external "$work/prog"; c diff.drv.textconv "$work/prog"
c diff.drv.command "$work/prog"; c merge.drv.driver "$work/prog %A"; c filter.drv.clean "$work/prog"
c filter.drv.smudge "$work/prog"; c merge.renormalize true; c hook.own.command "$work/prog"
c hook.own.event reference-transaction; c gpg.program "$work/prog"; c core.editor "$work/prog"
: > "$mark"
old=$(at "$IB"); t2=$(at "$IB-t2")
quiet_land() { # land without the root check, whose own git calls would run the planted programs
  refs0=$(git -c core.hooksPath=/dev/null -C "$P" for-each-ref --format='%(refname) %(objectname) %(symref)')
  (cd "$P" && python3 -I "$L" "$@") >"$work/out" 2>"$work/err" </dev/null; rc=$?
  out=$(cat "$work/out"); err=$(cat "$work/err")
}
quiet_land task "$(R)" login t2
is "no hook, monitor, pager, diff program or filter of the config runs" "$(cat "$mark")" ""
landed "task: lands with all of them configured" "$IB" "$old" "$t2" "Merge branch '$IB-t2' into $IB"
: > "$mark"
quiet_land task "$(R)" login t1
is "a merge driver of the config does not run either" "$(cat "$mark")" ""
refused "task: a file both sides changed that has a merge driver is a conflict" "conflict: lib/a.txt"

project
on "$IB" 'printf "more\n" >> docs/sub/CLAUDE.md'
git -C "$P" replace "$(git -C "$P" rev-parse "$IB:docs/sub")" "$(git -C "$P" rev-parse main:docs/sub)"
finish
refused "finish: a replacement object does not hide a change" "protected: docs/sub/CLAUDE.md"
project
on "$IB" 'printf "more\n" >> CLAUDE.md'
m=$(at main); i=$(at "$IB")
refs0=$(refs)
out=$(cd "$P" && GIT_DIR=$work/base/.git GIT_INDEX_FILE=$work/none GIT_EXTERNAL_DIFF=false GIT_TRACE=$work/trace \
  python3 -I "$L" finish "$(R)" login "$i" "$m" --target main 2>"$work/err"); rc=$?; err=$(cat "$work/err")
refused "finish: git variables of the caller change nothing" "protected: CLAUDE.md"
[ ! -e "$work/trace" ] && ok "no trace file is written for the caller's GIT_TRACE" || bad "a trace file was written"

# ---------------------------------------------------------------- signing
project
on "$IB" 'printf "x\n" > src/x.txt'
printf '#!/bin/sh\ncat >/dev/null\nprintf "\\n[GNUPG:] SIG_CREATED D 1 8 00 0 FAKE\\n" >&2\nprintf -- "-----BEGIN PGP SIGNATURE-----\\n\\nFAKE\\n-----END PGP SIGNATURE-----\\n"\n' > "$work/sign"
printf '#!/bin/sh\necho "no key" >&2\nexit 2\n' > "$work/nosign"
chmod +x "$work/sign" "$work/nosign"
git -C "$P" config gpg.program "$work/nosign"
git -C "$P" config commit.gpgsign true
finish; failed "the project signs commits and the signing fails" "git commit-tree failed"
git -C "$P" config gpg.program "$work/sign"
finish
is "finish: the merge commit is signed when the project signs commits" "$rc|$(git -C "$P" cat-file commit main | grep -c '^gpgsig')" "0|1"
project
on "$IB" 'printf "x\n" > src/x.txt'
git -C "$P" config gpg.program "$work/nosign"
finish
is "finish: not signed when the project does not sign" "$rc|$(git -C "$P" cat-file commit main | grep -c '^gpgsig')" "0|0"

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
