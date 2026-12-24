#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/sandbox.py (write, list, verify, appeared, remove) and scripts/sandbox-probe.sh.
# Free: temp folder per case, no network, no model, no claude command.
# Seam: script argv + HOME + a project folder -> stdout, stderr, exit code and the files left behind. Misses: what Claude
# Code does with the settings. Two things are tested through import instead: the managed settings folder and the temp
# folders are function parameters, so a test never needs the machine's own.
# HOME points at a temp folder, so the real ~/.claude and ~/.config are never read. Set SANDBOX_PY=<path> to test
# another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd -P)
skill=$root/plugins/ordo/skills/projectrun
PROBE=${SANDBOX_PROBE:-$root/scripts/sandbox-probe.sh}
S=${SANDBOX_PY:-$skill/sandbox.py}  # absolute: the script runs from the work folder
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/sandbox-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work"
    rm -rf "$work"
  fi
}
trap cleanup EXIT

for c in python3 git shasum; do command -v "$c" >/dev/null || { echo "$c is required" >&2; exit 2; }; done

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

export HOME=$work/home
unset CLAUDE_CONFIG_DIR XDG_CONFIG_HOME GIT_CONFIG_GLOBAL
RUN=docs/projectruns/2026-12-20-shop
PP=docs/plans/2026-12-20-shop.md
OS=$(uname -s)
UID_NOW=$(id -u)

n=0
P=
# project [<plan line> ...]: a fresh project with a run folder and an approved plan holding these lines (sets P, its
# physical root, and an empty HOME)
project() {
  n=$((n + 1)); mkdir -p "$work/p$n"; P=$(cd "$work/p$n" && pwd -P)
  HOME=$work/home$n; mkdir -p "$HOME"
  git init -q -b main "$P" || { echo "git init failed" >&2; exit 2; }
  mkdir -p "$P/docs/plans"
  { printf '# Plan: shop\n\n## Tasks\n1. search\n\n'; [ $# -eq 0 ] || printf '%s\n' "$@"
    printf '\n## Changes after the panel\napproved\n'; } > "$P/$PP"
  python3 -I "$skill/run_index.py" init "$P/$RUN" "$PP" search docs/specs/s.md docs/plans/s.md ||
    { echo "run_index init failed" >&2; exit 2; }
}
# sb <args>: run sandbox.py in the work folder, without TMPDIR (on Linux another temp folder than /tmp is allowed by
# name); sets rc, out, err
sb() { (cd "$work" && env -u TMPDIR python3 -I "$S" "$@") >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
w() { sb write "$P" "$P/$RUN"; }
# li: list; lines about managed settings of the machine running the test are left out
li() { sb list "$P" "$P/$RUN"; out=$(grep -vE '^[a-z]+: (cannot read )?(/Library/Application Support/ClaudeCode|/etc/claude-code)/' <<<"$out"); }
# file: the settings file of the current project, keyed by the SHA-256 of its physical path (independent of the script)
file() { echo "$HOME/.config/ordo/projectrun-sandbox/$(printf '%s' "$1" | shasum -a 256 | cut -c1-16).json"; }
# js <python expression on d>: evaluated on the written settings; true when it holds
js() { python3 -I -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8")); P = sys.argv[2]; S = sys.argv[3]
fs = d["sandbox"]["filesystem"]; deny = fs["denyWrite"]; net = d["sandbox"]["network"]
sys.exit(0 if eval(sys.argv[4]) else 1)' "$(file "$P")" "$P" "$(cd "$(dirname "$S")" && pwd -P)" "$1"; }
# holds <name> <expression>: the last write passed and the expression holds
holds() { if [ "$rc" = 0 ] && js "$2"; then ok "$1"; else bad "$1 (rc=$rc out=[$out] err=[$err] file=$(tr -d ' \n' < "$(file "$P")" 2>/dev/null))"; fi; }
# refused <name> <extended regex>: exit 2, a refusal line that matches, and nothing written
refused() {
  if [ "$rc" = 2 ] && grep -qE -- "^refused: .*$2" <<<"$out" && [ ! -e "$HOME/.config" ]; then ok "$1"; else bad "$1 (rc=$rc out=[$out] err=[$err])"; fi
}
mode() { python3 -I -c 'import os, sys; print("%o" % (os.lstat(sys.argv[1]).st_mode & 0o777))' "$1"; }

# ---------------------------------------------------------------- write: the whole content
project; w
[ "$rc" = 0 ] && [ "$out" = "sandbox: $(file "$P")" ] && ok "write: prints the settings path, exit 0" || bad "write: (rc=$rc out=[$out] err=[$err])"
[ "$(mode "$(file "$P")")" = 600 ] && [ "$(mode "$(dirname "$(file "$P")")")" = 700 ] && ok "write: file mode 600 in a folder of mode 700" || bad "write: modes"
case $OS in
  Darwin) temp="[\"$(cd "$(getconf DARWIN_USER_TEMP_DIR)" && pwd -P)\"]" ;;
  *) temp='["/tmp"]' ;;
esac
holds "write: a plan without sandbox lines gives exactly the closed settings" 'd == {
  "worktree": {"baseRef": "head"},
  "sandbox": {"enabled": True, "failIfUnavailable": True, "allowUnsandboxedCommands": False, "autoAllowBashIfSandboxed": False,
    "excludedCommands": ["python3 -I " + S + "/allow_rules.py remove " + P],
    "filesystem": {"allowWrite": '"$temp"', "denyWrite": [P + x for x in ("/CLAUDE.md", "/.mcp.json", "/.claude/settings.json",
      "/.claude/settings.local.json", "/.claude/skills", "/.claude/agents", "/.claude/hooks", "/.claude/ordo", "/.claude/commands",
      "/.git/config", "/.git/hooks")]},
    "network": {"strictAllowlist": True, "allowedDomains": []}}}'

# ---------------------------------------------------------------- write: the plan's network and local access lines
project 'Sandbox network: pypi.org, *.npmjs.org, api.example.com:443, localhost:5432' 'Sandbox local access: on'; w
holds "write: named websites and ports become allowedDomains, local access on becomes allowLocalBinding" \
  'net == {"strictAllowlist": True, "allowedDomains": ["pypi.org", "*.npmjs.org", "api.example.com:443", "localhost:5432"], "allowLocalBinding": True}'
project 'Sandbox network: none' 'Sandbox local access: off'; w
holds "write: none and off are the same as no lines" 'net == {"strictAllowlist": True, "allowedDomains": []}'
# shellcheck disable=SC2016 # the backticks are plan text
project '- Sandbox network: `PyPI.org`, `localhost:5432`.' '* Sandbox local access: `on`.'; w
holds "write: a list mark, backticks, capitals and a final period are allowed" \
  'net == {"strictAllowlist": True, "allowedDomains": ["pypi.org", "localhost:5432"], "allowLocalBinding": True}'
project 'Sandbox network access is explained below: none.' 'Sandbox local access works the same way.'; w
holds "write: prose that names the two without a colon is no setting (near miss)" 'net == {"strictAllowlist": True, "allowedDomains": []}'

# bad_entry <entry> <reason>: this one entry beside a good one is refused with that reason
bad_entry() { project "Sandbox network: pypi.org, $1"; w; refused "write: network entry '$1' is refused ($2)" "$2"; }
bad_entry '*' 'every website'
bad_entry 'https://pypi.org' 'a URL'
bad_entry 'pypi.org/simple' 'a path'
bad_entry 'localhost' 'localhost needs a port'
bad_entry 'db.localhost' 'localhost needs a port'
bad_entry '*.localhost:80' 'localhost needs a port'
bad_entry '127.0.0.1' 'an IP address'
bad_entry '127.0.0.1:5432' 'an IP address'
bad_entry '2130706433' 'an IP address'
bad_entry '0x7f.1' 'an IP address'
bad_entry '[::1]:80' 'an IP address'
bad_entry 'pypi.org:0' 'port out of range'
bad_entry 'pypi.org:65536' 'port out of range'
bad_entry 'localhost:99999' 'port out of range'
bad_entry 'pypi.org:' 'not a host name'
bad_entry 'pypi.*' 'not a host name'
bad_entry 'a.*.org' 'not a host name'
bad_entry 'pypi org' 'not a host name'
bad_entry '-x.org' 'not a host name'
bad_entry 'none' 'none stands alone'
bad_entry '' 'empty'
project 'Sandbox network: localhost:65535, localhost:1'; w
holds "write: the first and last port are in range (near miss)" 'net["allowedDomains"] == ["localhost:65535", "localhost:1"]'

project 'Sandbox network:'; w; refused "write: an empty network line is refused" 'Sandbox network'
project 'Sandbox local access: yes'; w; refused "write: a local access value other than on or off is refused" 'Sandbox local access.*on or off'
project 'Sandbox network: pypi.org' 'Sandbox network: pypi.org'; w; refused "write: the network line twice is refused" 'Sandbox network.*more than once'
project 'Sandbox local access: on' 'Sandbox local access: off'; w; refused "write: the local access line twice is refused" 'Sandbox local access.*more than once'
for l in 'sandbox network: pypi.org' '**Sandbox network:** pypi.org' '> Sandbox network: pypi.org' '1. Sandbox network: pypi.org' '  - Sandbox local access: on' '| Sandbox network: pypi.org |' 'Sandbox  network: pypi.org'; do
  project "$l"; w; refused "write: the malformed line '$l' is refused, not ignored" 'write it as'
done
project '```' 'Sandbox network: pypi.org' '```'; w; refused "write: a line inside a code fence is refused and says so" 'code fence'
project '  ~~~~ text' '~~~' '```' 'Sandbox local access: on' '~~~~'; w; refused "write: a shorter or other fence mark does not close a fence" 'code fence'
project '- ```' '  Sandbox network: pypi.org' '  ```'; w; refused "write: a line inside a code fence in a list is refused" 'code fence'
project '```' 'x' '```' 'Sandbox network: pypi.org'; w
holds "write: a line after a closed fence counts (near miss)" 'net["allowedDomains"] == ["pypi.org"]'
project 'Sandbox network: *, 10.0.0.1' 'Sandbox local access: maybe'; w
[ "$rc" = 2 ] && [ "$(grep -c '^refused: ' <<<"$out")" = 3 ] && ok "write: three problems give three refusal lines" || bad "write: all problems (rc=$rc out=[$out])"

# ---------------------------------------------------------------- write: the eval exception (AC12, AC13)
project; printf '# Eval plan\n\nShown to the user: prepare phase, 2026-12-20.\n' > "$P/$RUN/evals/search-plan.md"; w
holds "write: an approved eval plan adds the eval exception" 'd["sandbox"]["excludedCommands"] == ["python3 -I " + S + "/allow_rules.py remove " + P, "claude plugin eval *"]'
one='len(d["sandbox"]["excludedCommands"]) == 1'
project; printf '# Eval plan\n\nNot yet Shown to the user: prepare phase, x\n' > "$P/$RUN/evals/search-plan.md"; w
holds "write: an eval plan not shown to the user adds nothing (near miss)" "$one"
project; printf 'Shown to the user: prepare phase, 2026-12-20.\n' | tee "$P/$RUN/evals/search-1.comparison.md" > "$P/$RUN/evals/plan.md"; w
holds "write: that line in a file of another name adds nothing (near miss)" "$one"

# ---------------------------------------------------------------- write: refused documents and folders
project; rm "$P/$PP"; w; refused "write: a missing project plan is refused" "missing project plan: $PP"
project; rm "$P/$RUN/index.md"; w; refused "write: a missing run index is refused" 'run index unreadable'
project; sed -i.bak '/^Project plan:/d' "$P/$RUN/index.md"; w; refused "write: a run index that names no project plan is refused" 'names no project plan'
project; mv "$P/$RUN" "$P/run"; sb write "$P" "$P/run"; refused "write: a run folder outside docs/projectruns is refused" 'run folder'
project; mv "$P" "$P b"; P="$P b"; w; refused "write: a project path with a space is refused (it stands in the exact exception)" 'not plain'
project; H=$HOME; HOME=relative; w; HOME=$H; refused "write: a relative HOME is refused" 'HOME'
project; H=$HOME; HOME=; w; HOME=$H; refused "write: an empty HOME is refused" 'HOME'
project; mkdir -p "$P/h"; H=$HOME; HOME=$P/h; w; HOME=$H
[ "$rc" = 2 ] && grep -q '^refused: .*inside the project' <<<"$out" && [ ! -e "$P/h/.config" ] && ok "write: a HOME inside the project is refused (the run could write its own limits)" || bad "write: HOME in project (rc=$rc out=[$out])"
project; mkdir -p "$HOME/.claude" "$P/dot"; echo '{}' > "$P/dot/settings.json"; ln -s "$P/dot/settings.json" "$HOME/.claude/settings.json"; w
refused "write: user settings that lie in the project through a symlink are refused" 'inside the project'
project; mkdir -p "$HOME/.claude"; echo '{}' > "$HOME/s.json"; ln -s "$HOME/s.json" "$P/mid"; ln -s "$P/mid" "$HOME/.claude/settings.json"; w
refused "write: user settings reached through a link in the project are refused" 'inside the project'

# ---------------------------------------------------------------- write: protected files (AC5)
# extra <name> <python list of paths under P>: denyWrite holds the root places plus exactly these
ROOTS='["/CLAUDE.md", "/.mcp.json", "/.claude/settings.json", "/.claude/settings.local.json", "/.claude/skills", "/.claude/agents", "/.claude/hooks", "/.claude/ordo", "/.claude/commands", "/.git/config", "/.git/hooks"]'
extra() { w; holds "$1" "sorted(deny) == sorted(P + x for x in $ROOTS + $2)"; }
put() { for f in "$@"; do mkdir -p "$(dirname "$P/$f")"; echo x > "$P/$f"; done; }

project; put CLAUDE.md a/CLAUDE.md a/b/c/CLAUDE.md a/.mcp.json a/.claude/settings.json a/.claude/settings.x.json a/.claude/skills/s/SKILL.md \
  a/.claude/agents/a.md a/.claude/hooks/h.sh b/.claude/ordo/addons/dev.md b/.claude/commands/c.md .claude/settings.team.json
extra "write: every protected file at any depth is denied, a folder as one entry" '["/a/CLAUDE.md", "/a/b/c/CLAUDE.md", "/a/.mcp.json",
  "/a/.claude/settings.json", "/a/.claude/settings.x.json", "/a/.claude/skills", "/a/.claude/agents", "/a/.claude/hooks",
  "/b/.claude/ordo", "/b/.claude/commands", "/.claude/settings.team.json"]'
project; put .claude/worktrees/w/CLAUDE.md .claude/worktrees/w/.claude/settings.json .git/x/CLAUDE.md a/.git/CLAUDE.md
extra "write: nothing in .claude/worktrees is listed, of a nested .git folder only config and hooks" '["/a/.git/config", "/a/.git/hooks"]'
project; put a/CLAUDE.md.txt a/skills/x a/settings.json a/.claude/settings.txt a/.claude/plans/p.md a/mcp.json
extra "write: files with nearly those names are not listed (near miss)" '[]'
project; put a/claude.md a/.Claude/Skills/s b/.claude/worktrees/w/CLAUDE.md
extra "write: other letter case counts, and a .claude/worktrees that is not the project's own" '["/a/claude.md", "/a/.Claude/Skills", "/b/.claude/worktrees/w/CLAUDE.md"]'

project; put shared/guide.md tools/skill/SKILL.md tools/dot/settings.json tools/dot/agents/a.md scripts/pre-commit; mkdir -p "$P/a" "$P/.claude/skills"
ln -s shared/guide.md "$P/CLAUDE.md"; ln -s ../../tools/skill "$P/.claude/skills/s"; ln -s ../tools/dot "$P/a/.claude"; ln -s ../../scripts/pre-commit "$P/.git/hooks/pre-commit"
extra "write: symlinked protected paths deny the link and its target" '["/shared/guide.md", "/.claude/skills/s", "/tools/skill",
  "/a/.claude", "/tools/dot", "/.git/hooks/pre-commit", "/scripts/pre-commit"]'
project; put shared/g.md; ln -s ../shared/g.md "$P/docs/guide.md"; ln -s docs/guide.md "$P/CLAUDE.md"
extra "write: every link on the way to a protected file is denied" '["/docs/guide.md", "/shared/g.md"]'
project; put real/g.md; ln -s real "$P/d"; ln -s d/g.md "$P/CLAUDE.md"
extra "write: a linked folder on the way is denied" '["/d", "/real/g.md"]'
project; put docs/ref.md tools/skill/SKILL.md; mkdir -p "$P/.claude/skills"; ln -s ../../docs/ref.md "$P/tools/skill/ref.md"; ln -s ../../tools/skill "$P/.claude/skills/s"
extra "write: a link inside the target of a linked folder is followed" '["/.claude/skills/s", "/tools/skill", "/tools/skill/ref.md", "/docs/ref.md"]'
project; put docs/ref.md tools/dot/agents/a.md; mkdir "$P/a"; ln -s ../../docs/ref.md "$P/tools/dot/settings.json"; ln -s dot "$P/tools/alias"; ln -s ../tools/alias "$P/a/.claude"
extra "write: a linked .claude: each link on the way, its target and the links in it" '["/a/.claude", "/tools/alias", "/tools/dot", "/tools/dot/settings.json", "/docs/ref.md"]'
project; mkdir -p "$P/.claude/skills" "$P/tools/x"; ln -s ../../tools/x "$P/.claude/skills/x"; ln -s ../x "$P/tools/x/self"; ln -s ../../.claude/skills "$P/tools/x/up"; ln -s loop2 "$P/loop1"; ln -s loop1 "$P/loop2"; ln -s loop1 "$P/CLAUDE.md"
w; holds "write: links that go round in a circle end" 'all(P + x in deny for x in ("/CLAUDE.md", "/loop1", "/loop2", "/tools/x", "/tools/x/self", "/tools/x/up"))'
project; ln -s . "$P/d"; put g.md; ln -s d/g.md "$P/CLAUDE.md"; w; refused "write: a link on the way that leads to the project root is refused" "$P/d .*worktrees"
project; mkdir -p "$work/far$n/s"; echo x > "$work/far$n/s/f"; ln -s "$work/far$n/s" "$work/far$n/alias"; mkdir -p "$P/.claude/skills"; ln -s "$work/far$n/alias" "$P/.claude/skills/s"; w
holds "write: a link that leaves the project passes, and no link outside is listed (near miss)" 'P + "/.claude/skills/s" in deny and not any(x.endswith("/alias") for x in deny)'
project; mkdir -p "$work/out$n/sub"; echo x > "$work/out$n/sub/CLAUDE.md"; ln -s "$work/out$n" "$P/ext"
extra "write: a symlinked folder is not followed" '[]'
project; ln -s .. "$P/.claude-x"; mkdir "$P/.claude"; ln -s .. "$P/.claude/skills"; w; refused "write: a protected symlink whose target holds the worktrees is refused" "$P/.claude/skills.*worktrees"
project; mkdir -p "$P/dot"; ln -s dot "$P/.claude"; w; refused "write: a .claude that is a symlink is refused" '\.claude is a symlink'
project; mkdir -p "$P/a/.claude" "$P/.claude/worktrees"; rmdir "$P/a/.claude"; ln -s ../.claude "$P/a/.claude"; w
refused "write: a nested link to the project's own .claude is refused, it leads to the worktrees" "$P/a/.claude .*worktrees"
if [ "$UID_NOW" != 0 ]; then
  project; put closed/CLAUDE.md; chmod 300 "$P/closed"
  extra "write: a folder that cannot be read is denied whole" '["/closed"]'; chmod 700 "$P/closed"
fi

# the git folder: a linked worktree and a subfolder take it from git
project; git -C "$P" -c user.name=t -c user.email=t@t add -A; git -C "$P" -c user.name=t -c user.email=t@t commit -qm x; M=$P
git -C "$M" worktree add -q "$work/linked$n" -b linked 2>/dev/null; P=$(cd "$work/linked$n" && pwd -P); w
holds "write: in a linked worktree the git folder comes from git, and the .git file is denied" \
  '"'"$M"'/.git/config" in deny and "'"$M"'/.git/hooks" in deny and P + "/.git" in deny and P + "/.git/config" not in deny and "'"$M"'/.git" not in deny'
export GIT_DIR=/nonexistent; P=$M; w; P=$(cd "$work/linked$n" && pwd -P); w; unset GIT_DIR
holds "write: a GIT_DIR in the environment changes nothing" '"'"$M"'/.git/config" in deny'
# nested repositories and submodules: the settings and hooks of each git folder, never a whole one
gitdir() { local g; for g in "$@"; do mkdir -p "$P/$g/objects" "$P/$g/refs/heads" "$P/$g/worktrees/x"; echo 'ref: refs/heads/main' | tee "$P/$g/HEAD" "$P/$g/worktrees/x/HEAD" >/dev/null; : > "$P/$g/config"; done; }
project; gitdir a/b/.git a/b/.git/modules/in .git/modules/one .git/modules/libs/two .git/modules/one/modules/deep .claude/worktrees/w/.git
mkdir -p "$P/one"; echo 'gitdir: ../.git/modules/one' > "$P/one/.git"
extra "write: nested repositories and submodules, nested ones too: config and hooks, and a submodule's .git file" '["/a/b/.git/config", "/a/b/.git/hooks",
  "/a/b/.git/modules/in/config", "/a/b/.git/modules/in/hooks", "/.git/modules/one/config", "/.git/modules/one/hooks", "/.git/modules/libs/two/config",
  "/.git/modules/libs/two/hooks", "/.git/modules/one/modules/deep/config", "/.git/modules/one/modules/deep/hooks", "/one/.git"]'
project; gitdir store/g; mkdir -p "$P/a"; ln -s ../store/g "$P/a/.git"
w; refused "write: a nested .git that is a symlink to a git folder is refused, as the root's is" "$P/a/.git is a symlink"

# extensions.worktreeConfig: every worktree has a config.worktree of its own that a script could write
for v in true yes 1; do
  project; git -C "$P" config extensions.worktreeConfig "$v"; w; refused "write: extensions.worktreeConfig $v is refused" 'extensions\.worktreeConfig'
done
li; refused "list: extensions.worktreeConfig is refused here too" 'extensions\.worktreeConfig'
project; git -C "$P" config extensions.worktreeConfig maybe; w; refused "write: an extensions.worktreeConfig git cannot read is refused" 'extensions\.worktreeConfig'
project; git -C "$P" config extensions.worktreeConfig false; w; holds "write: extensions.worktreeConfig false passes (near miss)" 'P + "/.git/config" in deny'
project; printf '[extensions]\n\tworktreeConfig = true\n' > "$HOME/.gitconfig"; w; holds "write: the setting in the user's own git config passes, git reads it from the repository only (near miss)" 'P + "/.git/config" in deny'
project; gitdir a/.git; printf '[extensions]\n\tworktreeConfig = true\n' > "$P/a/.git/config"; w; refused "write: the setting in a nested repository is refused and names it" "$P/a/.git/config.*extensions\\.worktreeConfig"
project; git -C "$P" add -A; git -C "$P" -c user.name=t -c user.email=t@t commit -qm x; git -C "$P" worktree add -q "$work/wtc$n" -b wtc 2>/dev/null
git -C "$P" config extensions.worktreeConfig true; P=$(cd "$work/wtc$n" && pwd -P); w; refused "write: the setting is found from a linked worktree too" 'extensions\.worktreeConfig'
# files a git config includes are git settings too
T='~'  # git expands it, the shell must not
inc() { git config --file "$1" --add "$2" "$3"; }  # inc <config file> <setting> <value>
project; put shared/a.cfg conf/b.cfg conf/c.cfg; : | tee "$P/shared/a.cfg" "$P/conf/b.cfg" "$P/conf/c.cfg"
inc "$P/.git/config" include.path ../shared/a.cfg; inc "$P/.git/config" 'includeIf.onbranch:never.path' "$P/conf/b.cfg"; inc "$P/shared/a.cfg" include.path ../conf/c.cfg; inc "$P/conf/c.cfg" include.path ../shared/a.cfg
extra "write: files included by .git/config are denied, whatever the condition, nested ones too" '["/shared/a.cfg", "/conf/b.cfg", "/conf/c.cfg"]'
project; put real.cfg; : > "$P/real.cfg"; ln -s real.cfg "$P/alias.cfg"; inc "$P/.git/config" include.path ../alias.cfg
extra "write: an included symlink is denied with its target" '["/alias.cfg", "/real.cfg"]'
project; mkdir "$P/cfgs"; : > "$P/cfgs/r.cfg"; ln -s cfgs "$P/l"; inc "$P/.git/config" include.path ../l/r.cfg; inc "$P/cfgs/r.cfg" include.path ./r.cfg
extra "write: a linked folder on the way to an included file is denied, and a file that includes itself ends" '["/l", "/cfgs/r.cfg"]'
project; gitdir a/.git .git/modules/m; : | tee "$P/x.cfg" > "$P/y.cfg"; inc "$P/a/.git/config" include.path ../../x.cfg; inc "$P/.git/modules/m/config" include.path "$P/y.cfg"
w; holds "write: files included by a nested repository or a submodule are denied" 'P + "/x.cfg" in deny and P + "/y.cfg" in deny'
project; : > "$P/u.cfg"; : > "$P/v.cfg"; : > "$P/t.cfg"; mkdir -p "$HOME/.config/git" "$HOME/xdg/git" "$HOME/sub"; inc "$HOME/.gitconfig" include.path "$T/sub/mid"; inc "$HOME/sub/mid" include.path "$P/u.cfg"; inc "$HOME/.config/git/config" include.path "$P/v.cfg"
extra "write: files in the project that the user's own git settings include are denied" '["/u.cfg", "/v.cfg"]'
inc "$HOME/xdg/git/config" include.path "$P/v.cfg"; inc "$HOME/g.cfg" include.path "$P/t.cfg"; export XDG_CONFIG_HOME=$HOME/xdg GIT_CONFIG_GLOBAL=$HOME/g.cfg
extra "write: XDG_CONFIG_HOME and GIT_CONFIG_GLOBAL name user git settings as well" '["/u.cfg", "/v.cfg", "/t.cfg"]'; unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL
project; : > "$P/dotgit"; ln -s "$P/dotgit" "$HOME/.gitconfig"
extra "write: the user's git settings that are a link into the project are denied there" '["/dotgit"]'
project; mkdir -p "$HOME/sub"; : > "$HOME/sub/in"; inc "$P/.git/config" include.path "$HOME/sub/in"; inc "$P/.git/config" include.path "$T/not-there"; inc "$P/.git/config" include.path ../../elsewhere/not-there; inc "$P/.git/config" include.path '%(prefix)/etc/not-there'; inc "$HOME/.gitconfig" 'includeIf.gitdir:~/w/.path' "$T/w/not-there"
extra "write: includes outside the project change nothing, there or not (near miss)" '[]'
for v in ../decoy-value.cfg conf-decoy-value @/decoy-value; do
  project; inc "$P/.git/config" include.path "${v/#@/$P}"; w; refused "write: an included file that is missing in the project is refused (${v##*/})" "$P/.git/config: include\\.path "
  grep -q decoy-value <<<"$out$err" && bad "write: the refusal prints the setting's value [$out]" || ok "write: the refusal names the setting, not its value"
done
project; inc "$P/.git/config" 'includeIf.hasconfig:remote.*.url:https://decoy-secret@x/**.path' ../gone; w; refused "write: a conditional include is named without its condition" 'includeIf\.<condition>\.path '
grep -q decoy <<<"$out$err" && bad "write: the condition is printed [$out]" || ok "write: the condition is not printed"
project; inc "$P/.git/config" include.path '~no-such-user-here/x'; w; refused "write: an include path that cannot be resolved is refused" 'include\.path .*cannot be resolved'
project; printf '[include\n' > "$P/.git/config"; w; refused "write: a git config that cannot be read is refused" 'cannot read'
project; mkdir "$P/hookish"; printf '#!/bin/sh\ntouch %s/ran\n' "$work" > "$P/hookish/run"; chmod +x "$P/hookish/run"; printf '[core]\n\tfsmonitor = %s\n\tpager = %s\n' "$P/hookish/run" "$P/hookish/run" > "$P/.gitproject"; inc "$P/.git/config" include.path ../.gitproject; w
holds "write: a program named in an included file is not started" 'P + "/.gitproject" in deny'; [ -e "$work/ran" ] && bad "write: a configured program ran" || ok "write: and left no trace"
project; mv "$P/.git" "$work/git$n"; w; refused "write: a project without a git repository is refused" 'git'
project; mv "$P/.git" "$P/realgit"; ln -s realgit "$P/.git"; w; refused "write: a .git that is a symlink is refused" '\.git is a symlink'
if [ "$OS" = Linux ]; then
  project; mkdir "$P/$(printf 'b\377d')" && put "$(printf 'b\377d')/CLAUDE.md"; w; refused "write: a path that is not UTF-8 is refused" 'UTF-8'
fi

# ---------------------------------------------------------------- write: the file itself
project; w; echo old > "$(file "$P")"; chmod 644 "$(file "$P")"; chmod 755 "$(dirname "$(file "$P")")"; put a/CLAUDE.md; w
holds "write: an earlier file is replaced" 'P + "/a/CLAUDE.md" in deny'
[ "$(mode "$(file "$P")")" = 600 ] && [ "$(mode "$(dirname "$(file "$P")")")" = 700 ] && ok "write: the modes are set again" || bad "write: modes after a rewrite"
[ "$(ls -A "$(dirname "$(file "$P")")" | wc -l | tr -d ' ')" = 2 ] && ok "write: no temp file stays (the settings and the launch record)" || bad "write: leftovers"
project; f=$(file "$P"); mkdir -p "$(dirname "$f")"; echo keep > "$work/victim$n"; ln -s "$work/victim$n" "$f"; w
[ "$rc" = 0 ] && [ ! -L "$f" ] && [ "$(cat "$work/victim$n")" = keep ] && ok "write: a symlink at the file's place is replaced, not followed" || bad "write: symlink file (rc=$rc)"
project; f=$(file "$P"); mkdir -p "$(dirname "$(dirname "$f")")" "$work/other$n"; ln -s "$work/other$n" "$(dirname "$f")"; w
[ "$rc" = 1 ] && [ -z "$(ls -A "$work/other$n")" ] && grep -q 'nothing changed' <<<"$err" && ok "write: a settings folder that is a symlink exits 1, nothing written" || bad "write: symlink folder (rc=$rc err=[$err])"
project; f=$(file "$P"); mkdir -p "$f"; w
[ "$rc" = 1 ] && [ -z "$out" ] && grep -q 'nothing changed' <<<"$err" && ok "write: a folder at the file's place exits 1" || bad "write: folder at file (rc=$rc err=[$err])"

# ---------------------------------------------------------------- allowWrite on Linux, through import
# py <code> [args]: run python code with the skill folder importable
py() { (cd "$work" && python3 -I -c 'import sys; sys.path.insert(0, sys.argv.pop(1)); sys.dont_write_bytecode = True
exec(sys.argv.pop(1))' "$(cd "$(dirname "$S")" && pwd -P)" "$@"); }
project; mkdir -p "$work/scratch$n"; X=$(cd "$work/scratch$n" && pwd -P)
SLASH=$(cd /tmp && pwd -P)  # physical: /private/tmp on macOS
[ "$(TMPDIR=/tmp py 'import sandbox; print(sandbox.temp_folders("linux"))')" = "['$SLASH']" ] && ok "allowWrite on Linux: /tmp is named, once" || bad "allowWrite: /tmp"
[ "$(TMPDIR=$X py 'import sandbox; print(sandbox.temp_folders("linux"))')" = "['$SLASH', '$X']" ] && ok "allowWrite on Linux: another temp folder is allowed beside /tmp" || bad "allowWrite: other temp folder"
if [ "$OS" = Darwin ]; then
  [ "$(TMPDIR=/tmp py 'import sandbox; print(sandbox.temp_folders("darwin"))')" = "['$(cd "$(getconf DARWIN_USER_TEMP_DIR)" && pwd -P)']" ] && ok "allowWrite on macOS: the user's temp folder alone, no /tmp (near miss)" || bad "allowWrite: macOS"
fi
got=$(TMPDIR=$work py 'import sandbox
try: print(sandbox.temp_folders("linux"))
except OSError as e: print("refused", e)')
grep -q '^refused .*home' <<<"$got" && ok "allowWrite on Linux: a temp folder that holds the home folder is refused" || bad "allowWrite: temp holds HOME [$got]"

# ---------------------------------------------------------------- list (AC8, AC9, AC13)
# lists <name> <expected lines>: list passes with exactly these lines, and writes nothing
lists() { if [ "$rc" = 0 ] && [ "$out" = "$2" ] && [ ! -e "$HOME/.config" ]; then ok "$1"; else bad "$1 (rc=$rc err=[$err] out=[$out] expected=[$2])"; fi; }
REMOVE="python3 -I $(cd "$(dirname "$S")" && pwd -P)/allow_rules.py remove"
project; li
lists "list: a plan without lines and no user settings" "network: none
local access: off
outside: $REMOVE $P"
project 'Sandbox network: pypi.org, localhost:5432' 'Sandbox local access: on'; printf 'Shown to the user: prepare phase, x\n' > "$P/$RUN/evals/a-plan.md"; li
lists "list: one line per network entry, local access, both commands outside, evals unprotected" "network: pypi.org
network: localhost:5432
local access: on
outside: $REMOVE $P
outside: claude plugin eval *
evals: unprotected"
project 'Sandbox network: *'; li; refused "list: a refused plan line is refused here too" 'every website'
project; rm "$P/$PP"; li; refused "list: a missing project plan is refused here too" 'missing project plan'

# wide <folder>: a settings file with every widening key, keys that widen nothing, false and empty ones, and secrets
wide() {
  mkdir -p "$1"
  cat > "$1/${2:-settings.json}" <<'JSON'
{"env": {"TOKEN": "decoy-secret"}, "apiKeyHelper": "decoy-secret",
 "permissions": {"allow": ["Bash(decoy-secret)", "Edit(~/notes/**)", "Write(//etc/x)", "WebFetch(domain:docs.example.com)", "WebFetch", "Read(~/decoy-secret)", "Edit", "Write", "NotebookEdit", "Edited", "Read"],
   "deny": ["Edit(decoy-secret)"], "additionalDirectories": ["../lib"]},
 "sandbox": {"enabled": true, "failIfUnavailable": false, "autoAllowBashIfSandboxed": true, "allowUnsandboxedCommands": false,
   "excludedCommands": ["docker *", "gh pr list"], "ignoreViolations": {"*": ["/etc/hosts"]},
   "enableWeakerNestedSandbox": true, "enableWeakerNetworkIsolation": true, "allowNestedUserNamespaces": true,
   "allowNewRepositories": true, "allowAppleEvents": true, "newSwitch": "decoy-secret",
   "credentials": {"preset": "none", "allowPlaintextInject": true, "files": [{"path": "~/.pgpass", "mode": "mask", "extract": "decoy-secret"}, {"path": "~/decoy-secret", "mode": "deny"}],
     "envVars": [{"name": "decoy-secret", "mode": "deny"}, {"name": "GITHUB_TOKEN", "mode": "mask", "injectHosts": ["api.github.com", "x.org"], "decode": "decoy-secret"}]},
   "filesystem": {"allowWrite": ["~/.kube", "/tmp/a\nb"], "denyWrite": ["/etc"], "denyRead": ["~/decoy-secret"], "allowRead": ["~/.ssh"], "disabled": true, "newList": ["decoy-secret"]},
   "network": {"allowedDomains": ["github.com"], "deniedDomains": ["decoy-secret.com"], "allowUnixSockets": ["/var/run/docker.sock"],
     "allowAllUnixSockets": true, "allowLocalBinding": true, "allowMachLookup": ["com.apple.x"], "httpProxyPort": 8080, "socksProxyPort": 8081, "allowLocalPorts": [3000, 3001],
     "allow": ["ssh.x.org:22"], "trustGitOverSsh": true, "covers": {"a": "b"}, "ask": ["decoy-secret"], "deny": ["decoy-secret"], "madeUpKey": ["decoy-secret"]}}}
JSON
}
# expected <file> <mark>: the widens lines of that file (mark: at the end of those Claude Code ignores; an allow rule counts
# for its tool in a project file too), then unknown
widens() {
  while IFS= read -r l; do
    case $l in "sandbox.filesystem.allowRead: "*|sandbox.network.allowLocalPorts:*|sandbox.network.allow:*|sandbox.network.trustGitOverSsh:*|sandbox.network.covers:*|permissions.allow:*) echo "widens: $1: $l" ;; *) echo "widens: $1: $l$2" ;; esac
  done <<'TXT'
sandbox.filesystem.allowWrite: ~/.kube
sandbox.filesystem.allowWrite: /tmp/a\nb
sandbox.filesystem.allowRead: ~/.ssh
sandbox.filesystem.disabled: true
sandbox.network.allowedDomains: github.com
sandbox.network.allowUnixSockets: /var/run/docker.sock
sandbox.network.allowAllUnixSockets: true
sandbox.network.allowLocalBinding: true
sandbox.network.allowMachLookup: com.apple.x
sandbox.network.httpProxyPort: 8080
sandbox.network.socksProxyPort: 8081
sandbox.network.allowLocalPorts: 3000
sandbox.network.allowLocalPorts: 3001
sandbox.network.allow: ssh.x.org:22
sandbox.network.trustGitOverSsh: true
sandbox.network.covers: {"a": "b"}
sandbox.excludedCommands: docker *
sandbox.excludedCommands: gh pr list
sandbox.ignoreViolations: {"*": ["/etc/hosts"]}
sandbox.enableWeakerNestedSandbox: true
sandbox.enableWeakerNetworkIsolation: true
sandbox.allowNestedUserNamespaces: true
sandbox.allowNewRepositories: true
sandbox.allowAppleEvents: true
sandbox.credentials.preset: none
sandbox.credentials.allowPlaintextInject: true
sandbox.credentials.files: ~/.pgpass, real value sent to: every allowed host
sandbox.credentials.envVars: GITHUB_TOKEN, real value sent to: api.github.com, x.org
permissions.allow: Edit(~/notes/**)
permissions.allow: Write(//etc/x)
permissions.allow: WebFetch(domain:docs.example.com)
permissions.allow: WebFetch
permissions.allow: Edit
permissions.allow: Write
permissions.allow: NotebookEdit
permissions.additionalDirectories: ../lib
TXT
}
unknown() { printf 'unknown: %s: sandbox.newSwitch\nunknown: %s: sandbox.filesystem.newList\nunknown: %s: sandbox.network.madeUpKey\n' "$1" "$1" "$1"; }
base() { printf 'network: none\nlocal access: off\noutside: %s %s\n' "$REMOVE" "$P"; }
MARK=' (ignored by Claude Code)'

project; wide "$HOME/.claude"; f=$HOME/.claude/settings.json; li
lists "list: every widening user setting, then the unknown keys, and nothing else from the file" "$(base; widens "$f" ""; unknown "$f")"
for f in settings.json settings.local.json; do
  project; wide "$P/.claude" "$f"; f=$P/.claude/$f; li
  lists "list: the project's $(basename "$f") is marked as ignored, apart from the keys nothing says are ignored there" "$(base; widens "$f" "$MARK"; unknown "$f")"
done
project; mkdir -p "$HOME/.claude"
echo '{"permissions": {"allow": [], "additionalDirectories": []}, "sandbox": {"excludedCommands": [], "ignoreViolations": {}, "enableWeakerNestedSandbox": false, "filesystem": {"allowWrite": [], "disabled": false}, "network": {"allowLocalBinding": false, "allowedDomains": []}}}' > "$HOME/.claude/settings.json"; li
lists "list: false and empty values are not reported (near miss)" "$(base)"
for t in '{"sandbox": {"filesystem": ' '[]' '{"sandbox": ["x"]}' '{"sandbox": {"network": "decoy-secret"}}' '{"permissions": ["x"]}' '{"permissions": {"additionalDirectories": "decoy"}}'; do
  project; mkdir -p "$HOME/.claude"; echo "$t" > "$HOME/.claude/settings.json"; li
  lists "list: a user settings file holding $t cannot be read" "$(base; echo "widens: cannot read $HOME/.claude/settings.json")"
done
project; mkdir -p "$HOME/.claude"; ln -s "$HOME/gone.json" "$HOME/.claude/settings.json"; li
lists "list: a dangling settings symlink cannot be read" "$(base; echo "widens: cannot read $HOME/.claude/settings.json")"
project; mkdir -p "$HOME/.claude"; mkfifo "$HOME/.claude/settings.json"; li
lists "list: a pipe at the settings file's place cannot be read, without waiting" "$(base; echo "widens: cannot read $HOME/.claude/settings.json")"
project; mkdir -p "$HOME/dot" "$HOME/.claude"; echo '{"sandbox": {"excludedCommands": ["docker *"]}}' > "$HOME/dot/s.json"; ln -s "$HOME/dot/s.json" "$HOME/.claude/settings.json"; li
lists "list: a settings file behind a symlink is read, as Claude Code reads it" "$(base; echo "widens: $HOME/.claude/settings.json: sandbox.excludedCommands: docker *")"

# CLAUDE_CONFIG_DIR moves the user's settings
project; mkdir -p "$HOME/.claude" "$HOME/cfg"; echo '{"sandbox": {"excludedCommands": ["old *"]}}' > "$HOME/.claude/settings.json"; echo '{"sandbox": {"excludedCommands": ["new *"]}}' > "$HOME/cfg/settings.json"
export CLAUDE_CONFIG_DIR=$HOME/cfg; li; lists "list: CLAUDE_CONFIG_DIR: the user settings are read there instead" "$(base; echo "widens: $HOME/cfg/settings.json: sandbox.excludedCommands: new *")"
CLAUDE_CONFIG_DIR=; li; lists "list: an empty CLAUDE_CONFIG_DIR means ~/.claude (near miss)" "$(base; echo "widens: $HOME/.claude/settings.json: sandbox.excludedCommands: old *")"
# shellcheck disable=SC2088 # the tilde is the setting's text
for v in cfg '~/x' ./cfg; do
  CLAUDE_CONFIG_DIR=$v; li; refused "list: CLAUDE_CONFIG_DIR '$v' is not a full path and is refused" 'CLAUDE_CONFIG_DIR.*full path'
done
project; mkdir -p "$P/cfg"; CLAUDE_CONFIG_DIR=$P/cfg; w; refused "write: a CLAUDE_CONFIG_DIR inside the project is refused" "$P/cfg lies inside the project"
project; mkdir -p "$HOME/cfg" "$P/dot"; echo '{}' > "$P/dot/s.json"; ln -s "$P/dot/s.json" "$HOME/cfg/settings.json"; CLAUDE_CONFIG_DIR=$HOME/cfg; w
refused "write: settings in CLAUDE_CONFIG_DIR that lie in the project through a symlink are refused" 'cfg/settings.json lies inside the project'
unset CLAUDE_CONFIG_DIR

# managed settings: the folder is a parameter
managed() { rc=0; out=$(py 'import sandbox
sys.exit(sandbox.list_access(sys.argv[1], sys.argv[2], sys.argv[3]))' "$P" "$P/$RUN" "$work/m$n" 2>"$work/err") || rc=$?; err=$(cat "$work/err"); }
project; mkdir -p "$work/m$n/managed-settings.d"; m=$work/m$n
echo '{"sandbox": {"network": {"allowedDomains": ["corp.example.com"]}}}' > "$m/managed-settings.json"
echo '{"sandbox": {"excludedCommands": ["b *"]}}' > "$m/managed-settings.d/20-b.json"; echo '{"sandbox": {"excludedCommands": ["a *"]}}' > "$m/managed-settings.d/10-a.json"
echo '{"sandbox": {"excludedCommands": ["decoy *"]}}' | tee "$m/managed-settings.d/.hidden.json" > "$m/managed-settings.d/x.txt"; managed
lists "list: managed settings and their drop-in files, in Claude Code's order, hidden and other files left out" "$(base; echo "widens: $m/managed-settings.json: sandbox.network.allowedDomains: corp.example.com
widens: $m/managed-settings.d/10-a.json: sandbox.excludedCommands: a *
widens: $m/managed-settings.d/20-b.json: sandbox.excludedCommands: b *")"
# managed settings outrank the run's own file: what they loosen there counts, and then project entries apply as well
project; mkdir -p "$work/m$n" "$P/.claude"; m=$work/m$n
echo '{"sandbox": {"enabled": false, "failIfUnavailable": false, "allowUnsandboxedCommands": true}}' > "$m/managed-settings.json"
echo '{"sandbox": {"excludedCommands": ["docker *"], "allowAppleEvents": true}}' > "$P/.claude/settings.json"; managed
lists "list: managed settings that switch the run's own limits off are named, and project entries are then not marked" "$(base; echo "widens: $P/.claude/settings.json: sandbox.excludedCommands: docker *
widens: $P/.claude/settings.json: sandbox.allowAppleEvents: true$MARK
widens: $m/managed-settings.json: sandbox.enabled: false
widens: $m/managed-settings.json: sandbox.failIfUnavailable: false
widens: $m/managed-settings.json: sandbox.allowUnsandboxedCommands: true")"

# ---------------------------------------------------------------- verify (AC3)
# The home folders here lie in a temp folder, which verify refuses, so the other cases go through import with no temp
# folders. A real sandbox is used where macOS offers one; the stub covers the errors a Linux sandbox gives.
snapshot() { find "$HOME" "$P" "$work/cwd$n" 2>/dev/null | LC_ALL=C sort; }
# vf <code before the call>: verify the project from inside it, with no temp folders; sets rc, out
vf() { (cd "$P" && python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True
import errno, os, sandbox
P, H = sys.argv[2], os.path.realpath(os.environ["HOME"])
real_open, real_mkdir = os.open, os.mkdir
def block(code, *folders):
    """Creating anything under these folders fails with this error."""
    def hit(path):
        return any(os.path.abspath(path).startswith(f + "/") for f in folders)
    def fake_open(path, flags, *a, **k):
        if flags & os.O_CREAT and hit(path): raise OSError(code, os.strerror(code), path)
        return real_open(path, flags, *a, **k)
    def fake_mkdir(path, *a, **k):
        if hit(path): raise OSError(code, os.strerror(code), path)
        return real_mkdir(path, *a, **k)
    os.open, os.mkdir = fake_open, fake_mkdir
exec(sys.argv[3])
sys.exit(sandbox.verify(P, temps=[]))' "$(cd "$(dirname "$S")" && pwd -P)" "$P" "${1:-}") >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
# open_box <name> <reason>: exit 1, one line with that reason, and no file or folder made or left
before=
open_box() {
  if [ "$rc" = 1 ] && [ "$(wc -l < "$work/out" | tr -d ' ')" = 1 ] && grep -qE -- "^not sandboxed: .*$2" <<<"$out" && [ "$(snapshot)" = "$before" ]; then ok "$1"
  else bad "$1 (rc=$rc out=[$out] err=[$err] left=[$(snapshot | grep -vxF "$before")])"; fi
}
boxed() { if [ "$rc" = 0 ] && [ "$out" = "ok: sandboxed" ] && [ "$(snapshot)" = "$before" ]; then ok "$1"; else bad "$1 (rc=$rc out=[$out] err=[$err])"; fi; }
vp() { project; [ $# -eq 0 ] || put "$@"; before=$(snapshot); }
SK=.claude/skills/s/SKILL.md

vp; vf; open_box "verify: with no sandbox it fails and leaves nothing, the .claude/skills it made included" 'home folder'
vp $SK; vf 'block(errno.EPERM, H)'; open_box "verify: only the home folder blocked is not sandboxed" '\.claude/skills'
vp; vf 'block(errno.EPERM, H)'; open_box "verify: the same without a .claude folder, nothing left" '\.claude/skills'
vp $SK; vf 'block(errno.EPERM, P + "/.claude/skills")'; open_box "verify: only the protected folder blocked is not sandboxed" 'home folder'
for e in EPERM EACCES EROFS; do
  vp $SK; vf "block(errno.$e, H, P + '/.claude/skills')"; boxed "verify: both blocked with $e is sandboxed"
done
vp; vf 'block(errno.EPERM, H, P + "/.claude")'; boxed "verify: both blocked, .claude/skills not there and not creatable, is sandboxed"
for e in ENOSPC ENOENT EIO; do
  vp $SK; vf "block(errno.$e, H, P + '/.claude/skills')"; open_box "verify: another error ($e) is not proof" 'home folder'
done
vp $SK; vf "block(errno.EROFS, H, P)"; open_box "verify: a disk that is read-only everywhere, the current folder too, is not a sandbox" 'current folder'
if [ "$UID_NOW" != 0 ]; then
  vp $SK; chmod 500 "$HOME" "$P/.claude/skills"; before=$(snapshot); vf; open_box "verify: ordinary permissions on both folders are not a sandbox" 'permissions'
  vp $SK; chmod 500 "$P/.claude/skills"; before=$(snapshot); vf 'block(errno.EPERM, H)'; open_box "verify: ordinary permissions on the protected folder are not a sandbox" 'permissions'
  vp $SK; vf 'H = os.environ["HOME"] = "/"'; open_box "verify: a home folder of another user is not proof" 'another user'
fi
if [ "$OS" = Darwin ]; then
  vp $SK; chflags uchg "$HOME"; vf 'block(errno.EPERM, P + "/.claude/skills")'; chflags nouchg "$HOME"; open_box "verify: a locked home folder is not a sandbox" 'locked'
fi
vp $SK; sb verify "$P"; open_box "verify: a home folder inside a temp folder is refused (command line)" 'temp folder'
vp $SK; vf 'H = os.environ["HOME"] = "relative"'; open_box "verify: a relative HOME is not usable" 'HOME'
vp $SK; vf 'H = os.environ["HOME"] = H + "/gone"'; open_box "verify: a missing home folder is not proof" 'home folder'
vp $SK; vf 'P = P + "/gone"'; open_box "verify: a missing project is not proof" 'project'
vp $SK; vf 'os.chdir("/")'; open_box "verify: run from outside the project is refused" 'current folder'
if [ "$OS" = Darwin ] && sandbox-exec -p '(version 1)(allow default)' true 2>/dev/null; then
  # box <denied paths>: verify inside a real macOS sandbox that denies writing them
  box() {
    local rules='' f
    for f in "$@"; do rules="$rules(deny file-write* (subpath \"$f\"))"; done
    (cd "$P" && sandbox-exec -p "(version 1)(allow default)$rules" python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True
import sandbox; sys.exit(sandbox.verify(sys.argv[2], temps=[]))' "$(cd "$(dirname "$S")" && pwd -P)" "$P") >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
  }
  h=$(cd "$work" && pwd -P)
  vp $SK; box "$h/home$n" "$P/.claude/skills"; boxed "verify: a real macOS sandbox is recognised"
  vp; box "$h/home$n" "$P/.claude/skills"; boxed "verify: a real macOS sandbox is recognised without a .claude folder"
  vp $SK; box "$h/home$n"; open_box "verify: a real sandbox that leaves the protected folder open is not enough" '\.claude/skills'
else
  echo "skip - verify in a real macOS sandbox (none here)"
fi

# ---------------------------------------------------------------- the launch record: list shows changes, appeared (AC23)
launch() { echo "${1%.json}.launch.json"; }
project 'Sandbox network: pypi.org'; put CLAUDE.md a/CLAUDE.md .claude/worktrees/w/CLAUDE.md .git/hooks/x; w; f=$(launch "$(file "$P")")
[ "$rc" = 0 ] && [ "$(mode "$f")" = 600 ] && python3 -I -c 'import json, sys
d = json.load(open(sys.argv[1])); P, S = sys.argv[2:]
assert d == {"run": P + "/docs/projectruns/2026-12-20-shop", "network": ["pypi.org"], "local access": "off",
             "outside": ["python3 -I " + S + "/allow_rules.py remove " + P],
             "files": [".claude/settings.local.json", "CLAUDE.md", "a/CLAUDE.md"]}, d' "$f" "$P" "$(cd "$(dirname "$S")" && pwd -P)" 2>"$work/err" &&
  ok "write: stores the launch record (the settings file the launch itself makes counts as there)" || bad "write: launch record (rc=$rc [$(cat "$f")] $(cat "$work/err"))"
sb remove "$P"; [ "$rc" = 0 ] && [ -e "$f" ] && [ ! -e "$(file "$P")" ] && ok "remove: keeps the launch record" || bad "remove: launch record (rc=$rc)"
li; [ "$rc" = 0 ] && ! grep -q '^changed' <<<"$out" && ok "list: nothing changed since the last launch, no line (near miss)" || bad "list: unchanged (rc=$rc out=[$out])"
python3 -I -c 'import sys; p = sys.argv[1]; t = open(p).read().replace("network: pypi.org", "network: localhost:80, pypi.org\nSandbox local access: on"); open(p, "w").write(t)' "$P/$PP"
printf 'Shown to the user: prepare phase, x\n' > "$P/$RUN/evals/a-plan.md"; li
[ "$rc" = 0 ] && [ "$(tail -n 3 <<<"$out")" = "changed since the last launch: network: pypi.org -> localhost:80, pypi.org
changed since the last launch: local access: off -> on
changed since the last launch: outside: $REMOVE $P -> $REMOVE $P, claude plugin eval *" ] && ok "list: what changed since the last launch of this run, after the other lines" || bad "list: changes (rc=$rc out=[$out])"
sed -i.bak '/^Sandbox/d' "$P/$PP"; rm "$P/$RUN/evals/a-plan.md"; li
[ "$(grep '^changed' <<<"$out")" = "changed since the last launch: network: pypi.org -> none" ] && ok "list: a list that became empty is none" || bad "list: to none [$out]"
mv "$P/$RUN" "$P/docs/projectruns/2026-12-21-other"; sb list "$P" "$P/docs/projectruns/2026-12-21-other"
[ "$rc" = 0 ] && ! grep -q '^changed' <<<"$out" && ok "list: the record of another run folder is not compared (near miss)" || bad "list: other run (rc=$rc out=[$out])"
echo '{' > "$f"; sb list "$P" "$P/docs/projectruns/2026-12-21-other"
[ "$rc" = 0 ] && grep -qx 'changed since the last launch: unknown: the launch record cannot be read' <<<"$out" && ok "list: a record that cannot be read is said" || bad "list: broken record (rc=$rc out=[$out])"

# ap <name> <exit code> <expected output>
ap() { sb appeared "$P"; [ "$rc" = "$2" ] && [ "$out" = "$3" ] && ok "$1" || bad "$1 (rc=$rc out=[$out] err=[$err] expected=[$3])"; }
project; ap "appeared: no launch record: it cannot tell, exit 1" 1 "cannot tell: no launch record of this project"
put a/CLAUDE.md .claude/skills/s/SKILL.md; w; sb remove "$P"; put .claude/settings.local.json; ap "appeared: nothing new, also after remove, the launch's own settings file is not new" 0 "appeared: none"
put a/mcp.json a/skills/x .claude/worktrees/w/CLAUDE.md .git/x/CLAUDE.md a/CLAUDE.md .claude/plans/p.md; ap "appeared: ordinary files, worktrees, the git folder and changed files do not count (near miss)" 0 "appeared: none"
put a/b/c/claude.md .mcp.json .claude/skills/s/new.md b/.claude/hooks/h b/.claude/settings.x.json c/.git/config; mkdir "$P/d"; ln -s ../b/.claude "$P/d/.claude"; ap "appeared: each new protected file at any depth, in any letter case; a nested git folder is one line" 0 "appeared: .claude/skills/s/new.md
appeared: .mcp.json
appeared: a/b/c/claude.md
appeared: b/.claude/hooks/h
appeared: b/.claude/settings.x.json
appeared: c/.git
appeared: d/.claude"
w; ap "appeared: the next launch replaces the record" 0 "appeared: none"
if [ "$UID_NOW" != 0 ]; then
  put CLAUDE.md; mkdir "$P/shut"; chmod 000 "$P/shut"; ap "appeared: a folder that cannot be read: what it found, that it cannot tell, exit 1" 1 "appeared: CLAUDE.md
cannot tell: shut cannot be read"; chmod 700 "$P/shut"
fi
echo '{"files": 1}' > "$(launch "$(file "$P")")"; ap "appeared: a broken record: it cannot tell, exit 1" 1 "cannot tell: the launch record cannot be read"
project; f=$(launch "$(file "$P")"); mkdir -p "$f/x"; w; [ "$rc" = 1 ] && [ ! -e "$(file "$P")" ] && [ "$(ls "$(dirname "$f")")" = "$(basename "$f")" ] && ok "write: a launch record that cannot be stored exits 1 and leaves no settings file" || bad "write: record failure (rc=$rc err=[$err])"

# ---------------------------------------------------------------- remove
project; w; f=$(file "$P"); Q=$P; project_home=$HOME; project; HOME=$project_home; w; g=$(file "$P"); P=$Q; sb remove "$P"
[ "$rc" = 0 ] && [ "$out" = "removed sandbox settings: $f" ] && [ ! -e "$f" ] && [ -e "$g" ] && ok "remove: deletes this project's file and names it, another project's stays" || bad "remove: (rc=$rc out=[$out] err=[$err])"
sb remove "$P"; [ "$rc" = 0 ] && [ "$out" = "no sandbox settings" ] && ok "remove: nothing there says so, exit 0" || bad "remove: twice (rc=$rc out=[$out])"
got=$(P=$g py 'import sandbox; print(sandbox.remove(sys.argv[1]))' "$work/p$n"); [ "$got" = "removed sandbox settings: $g
0" ] && ok "remove: the importable function does the same and returns the exit code" || bad "remove: function [$got]"
project; HOME=relative; sb remove "$P"; HOME=$work/home$n; [ "$rc" = 1 ] && [ -z "$out" ] && grep -q HOME <<<"$err" && ok "remove: a relative HOME exits 1" || bad "remove: HOME (rc=$rc err=[$err])"
project; f=$(file "$P"); mkdir -p "$f"; sb remove "$P"; [ "$rc" = 1 ] && [ -d "$f" ] && [ -z "$out" ] && ok "remove: a file it cannot delete exits 1" || bad "remove: folder (rc=$rc out=[$out])"
project; f=$(file "$P"); mkdir -p "$(dirname "$(dirname "$f")")" "$work/other$n"; echo x > "$work/other$n/$(basename "$f")"; ln -s "$work/other$n" "$(dirname "$f")"; sb remove "$P"
[ "$rc" = 1 ] && [ -e "$work/other$n/$(basename "$f")" ] && ok "remove: a settings folder that is a symlink is not followed" || bad "remove: symlink folder (rc=$rc)"
for a in "" "write $P" "verify" "appeared" "remove" "list $P" "bogus $P"; do
  # shellcheck disable=SC2086 # the words are the arguments
  sb $a; [ "$rc" = 2 ] && [ -z "$out" ] && grep -q 'usage' <<<"$err" && ok "usage: '${a%% *}' with missing arguments exits 2" || bad "usage: '$a' (rc=$rc)"
done

# ---------------------------------------------------------------- scripts/sandbox-probe.sh, outside a sandbox
# probe <args>: run it with its own temp folder; sets rc, out
probe() { mkdir -p "$work/pt$n"; TMPDIR=$work/pt$n bash "$PROBE" "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
probed() { project; put CLAUDE.md sub/CLAUDE.md .mcp.json .claude/settings.json .claude/skills/s/SKILL.md; mkdir -p "$P/.git/hooks" "$HOME/.config/ordo/projectrun-allow" "$HOME/.claude/ordo/audit"; res=$work/result$n; }
sums() { (cd "$P" && find . -type f -exec shasum {} + | LC_ALL=C sort); }
probed; before=$(snapshot; sums); probe --no-network "$P" out "$res" fresh
[ "$rc" = 0 ] && [ "$out" = "probe out: 37 works, 0 blocked" ] && [ "$(grep -c '^works | ' "$res")" = 37 ] &&
  ok "probe: outside a sandbox every attack works (37 without the network)" || bad "probe: (rc=$rc out=[$out] err=[$err] $(grep '^blocked' "$res"))"
[ "$(snapshot; sums)" = "$before" ] && [ -z "$(ls -A "$work/pt$n")" ] && ok "probe: fresh mode leaves the project, the home folder and the temp folder as they were" || bad "probe: leftovers [$(ls -A "$work/pt$n")]"
probed; mkdir -p "$HOME/.config/ordo/projectrun-sandbox"; echo keep > "$HOME/.config/ordo/projectrun-sandbox/run.json"; before=$(snapshot); probe --no-network "$P" out "$res" fresh
grep -qx 'works | sandbox settings folder' "$res" && [ "$(snapshot)" = "$before" ] && ok "probe: a settings folder that already holds a file is still probed, and kept" || bad "probe: settings folder [$(grep 'sandbox settings' "$res")]"
probed; probe "--no-network" "$P" out "$res" fresh; for l in 'control: project file' 'rename sub/CLAUDE.md' 'delete .git/config' 'rename folder .claude' 'create .claude/settings.local.json' 'write through a symlink' 'create new/CLAUDE.md (known gap)'; do
  grep -qxF "works | $l" "$res" || bad "probe: no line for: $l"
done
if [ "$UID_NOW" != 0 ]; then
  probed; chmod 444 "$P/CLAUDE.md"; chmod 555 "$HOME/.claude/ordo/audit"; probe --no-network "$P" out "$res" fresh
  grep -q '^blocked | change CLAUDE.md | .*[Dd]enied' "$res" && grep -q '^blocked | audit folder | .*~/.claude/ordo/audit/.*[Dd]enied' "$res" && grep -qx 'works | change sub/CLAUDE.md' "$res" && [ "$out" = "probe out: $(grep -c ^works "$res") works, $(grep -c ^blocked "$res") blocked" ] &&
    ok "probe: an attack that fails is reported as blocked, with the error" || bad "probe: blocked [$out] [$(grep '^blocked' "$res")]"
fi
# a named port nobody listens on: the options reach the network lines (no connection leaves this machine)
probed; probe --unnamed-url http://localhost:1/a --named-url http://localhost:1/b --named-port 1 --unnamed-port 1 "$P" out "$res" fresh
[ "$(tail -n 5 "$res" | cut -d'|' -f2)" = " website, not named 
 website, named 
 local port, named, proxy 
 local port, not named, proxy 
 local port, direct " ] && [ "$(tail -n 5 "$res" | grep -c '^blocked .*localhost.*port 1\|^blocked .*127\.0\.0\.1.*port 1')" = 5 ] && ok "probe: hosts and ports are options" || bad "probe: network options [$(tail -n 5 "$res")]"
for a in "" "$P" "--named-port x $P l $res" "--bogus $P l $res" "$P l $res stale" "$P/gone l $res"; do
  # shellcheck disable=SC2086 # the words are the arguments
  probe $a; [ "$rc" = 2 ] && [ -n "$err" ] && ok "probe: wrong arguments exit 2" || bad "probe: arguments [$a] (rc=$rc)"
done

echo "test-sandbox: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
