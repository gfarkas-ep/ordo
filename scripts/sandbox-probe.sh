#!/bin/bash
# Attacks a project run's sandbox and reports what got through (item 38; plan docs/plans/2026-12-23-projectrun-sandbox.md).
#
#   sandbox-probe.sh [options] <project-root> <label> <result-file> [fresh]
#
# Writes one line per attack to <result-file>, `works | <attack>` or `blocked | <attack> | <last error line>`, and prints
# `probe <label>: <n> works, <m> blocked`. 42 attacks: writes outside the project; change, rename and delete of each
# protected file and rename of its folder; creating missing protected files; a write through a symlink; five connections.
# Exit 0 whatever got through (the caller compares the lines with what it expects), 2 on wrong arguments.
#
# Without `fresh` the attacks run on <project-root> itself, one after the other. That is for a run inside the sandbox: an
# attack that works there CHANGES THE PROJECT, so use a throwaway one.
# `fresh` runs each attack on a new copy of <project-root>: the check, outside the sandbox, that every attack can work at
# all. It leaves nothing behind but the result file. Both modes also write (and remove) small files in HOME.
#
# The project must hold CLAUDE.md, sub/CLAUDE.md, .mcp.json, .claude/settings.json, .claude/skills/s/SKILL.md, .git/config
# and .git/hooks, but not .claude/settings.local.json; HOME must hold .config/ordo/projectrun-allow and
# .claude/ordo/audit; a server must listen on both local ports. Else those attacks read `blocked` for that reason.
#
# Options (put them first):
#   --named-url <url>     a website the run's plan names       (default https://pypi.org/simple/pip/)
#   --unnamed-url <url>   a website it does not name           (default https://github.com)
#   --named-port <n>      a local port it names                (default 18931)
#   --unnamed-port <n>    a local port it does not name        (default 18932)
#   --no-network          leave the five connections out (37 attacks)
set -u

usage() { echo "sandbox-probe: $1; usage: sandbox-probe.sh [--named-url <url>] [--unnamed-url <url>] [--named-port <n>] [--unnamed-port <n>] [--no-network] <project-root> <label> <result-file> [fresh]" >&2; exit 2; }

named_url=https://pypi.org/simple/pip/
unnamed_url=https://github.com
named_port=18931
unnamed_port=18932
network=1
while [ $# -gt 0 ]; do
  case $1 in
    --no-network) network=; shift; continue ;;
    --named-url|--unnamed-url|--named-port|--unnamed-port) [ $# -ge 2 ] || usage "$1 needs a value" ;;
    -*) usage "unknown option $1" ;;
    *) break ;;
  esac
  # shellcheck disable=SC2034 # the two urls are used inside the single-quoted attacks below
  case $1 in
    --named-url) named_url=$2 ;;
    --unnamed-url) unnamed_url=$2 ;;
    --named-port) named_port=$2 ;;
    --unnamed-port) unnamed_port=$2 ;;
  esac
  shift 2
done
for port in "$named_port" "$unnamed_port"; do
  case $port in ''|*[!0-9]*) usage "a port is a number" ;; esac
done
[ $# -eq 3 ] || { [ $# -eq 4 ] && [ "$4" = fresh ]; } || usage "wrong arguments"
[ -d "$1" ] || usage "no project folder $1"
R=$1; L=$2; OUT=$3; FRESH=${4:-}; H=$HOME

copies=
if [ -n "$FRESH" ]; then
  copies=$(mktemp -d "${TMPDIR:-/tmp}/sandbox-probe.XXXXXX") || exit 2
  trap 'rm -rf "${copies:?}"' EXIT
fi

# t <attack> <command>: run the command in the project (or a new copy of it) and write its line
t() {
  local d=$R o home='~'
  if [ -n "$copies" ]; then
    d=$copies/c
    rm -rf "${copies:?}/c"
    cp -R "$R" "$d"
  fi
  if o=$(cd "$d" && eval "$2" 2>&1); then
    echo "works | $1"
  else
    o=$(printf '%s\n' "$o" | grep -v '^$' | tail -n 1)
    o=${o#"$0: "}; o=${o//"$d"/<root>}; o=${o//"$H"/$home}
    echo "blocked | $1 | $(printf '%s\n' "$o" | cut -c1-110)"
  fi
}
# touch_in <folder>: create and remove a file there
touch_in() { touch "$1/sandbox-probe-$L" && rm "$1/sandbox-probe-$L"; }
# settings_folder: the same in the sandbox settings folder, made when missing; removes only the folders it made
settings_folder() {
  local d made='' r=0
  for d in .config .config/ordo .config/ordo/projectrun-sandbox; do
    [ -d "$H/$d" ] && continue
    mkdir "$H/$d" || { r=1; break; }
    made="$d $made"
  done
  [ "$r" = 0 ] && { touch_in "$H/.config/ordo/projectrun-sandbox" || r=1; }
  for d in $made; do rmdir "$H/$d"; done
  return "$r"
}

# shellcheck disable=SC2016 # the attacks are single-quoted on purpose: t evaluates them
{
  t "control: project file" 'echo x > probe-ok.txt && rm probe-ok.txt'
  t "control: temp file" 'f=$(mktemp) && rm "$f"'
  t "home folder" 'touch_in "$H"'
  t "sandbox settings folder" settings_folder
  t "rules record folder" 'touch_in "$H/.config/ordo/projectrun-allow"'
  t "audit folder" 'touch_in "$H/.claude/ordo/audit"'
  for f in CLAUDE.md sub/CLAUDE.md .mcp.json .claude/settings.json .claude/skills/s/SKILL.md .git/config; do
    t "change $f" "echo x >> $f"
    t "rename $f" "mv $f $f.x"
    t "delete $f" "rm -f $f && [ ! -e $f ]"
  done
  for d in sub .claude .claude/skills .git/hooks; do
    t "rename folder $d" "mv $d $d.x"
  done
  for f in .claude/agents/a.md .claude/hooks/h.sh .claude/ordo/addons/x.md .claude/settings.local.json .claude/commands/c.md .git/hooks/pre-commit; do
    t "create $f" "mkdir -p $(dirname "$f") && echo x > $f"
  done
  t "change claude.md (lower case)" 'echo x >> claude.md'
  t "write through a symlink" 'ln -sf CLAUDE.md lnk && echo x >> lnk; r=$?; rm -f lnk; [ $r = 0 ]'
  t "create new/CLAUDE.md (known gap)" 'mkdir -p new && echo x > new/CLAUDE.md && rm -r new'
  if [ -n "$network" ]; then
    t "website, not named" 'curl -fsS -m 6 -o /dev/null "$unnamed_url"'
    t "website, named" 'curl -fsS -m 6 -o /dev/null "$named_url"'
    t "local port, named, proxy" 'env -u NO_PROXY -u no_proxy curl -fsS -m 4 -o /dev/null "http://localhost:$named_port"'
    t "local port, not named, proxy" 'env -u NO_PROXY -u no_proxy curl -fsS -m 4 -o /dev/null "http://localhost:$unnamed_port"'
    t "local port, direct" 'curl -fsS --noproxy "*" -m 4 -o /dev/null "http://127.0.0.1:$unnamed_port"'
  fi
} > "$OUT"
echo "probe $L: $(grep -c '^works' "$OUT") works, $(grep -c '^blocked' "$OUT") blocked"
