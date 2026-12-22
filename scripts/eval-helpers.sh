#!/bin/bash
# Shared helpers for the free eval test scripts (sourced, not run): counters (ok, bad, has, eq), throwaway
# sandbox and scaffold runners, the node-based grader regex check (rx), and case-shape checks. The sourcing
# script prints its own summary and exit status from $pass and $fail.
# Sets up: root, ev, tmp_root, work (throwaway dir, removed on EXIT), pass, fail, cases.

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
ev="$root/plugins/ordo/evals"
tmp_root=${TMPDIR:-/tmp}; tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/eval-test.XXXXXX")
trap '[ -n "${work:-}" ] && [ "${work#"$tmp_root"/}" != "$work" ] && rm -rf "$work"' EXIT

pass=0; fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL - $1"; }
has() { grep -qF -- "$2" "$3" 2>/dev/null && ok || bad "$1"; }
eq()  { [ "$2" = "$3" ] && ok || bad "$1 (want '$2', got '$3')"; }

cases=""
# case_basics <name> <tag> <scaffold: yes|no>: front matter, tag (batch), runs, graders, scaffold named
case_basics() {
  local c=$1
  cases="$cases $c"
  [ -f "$ev/$c/prompt.md" ] || { bad "$c: prompt.md missing"; return; }
  eq "$c: name" "name: $c" "$(sed -n 's/^\(name: .*\)$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: tag" "$2" "$(sed -n 's/^tags: \[\(.*\)\]$/\1/p' "$ev/$c/prompt.md")"
  eq "$c: runs 3" "runs: 3" "$(sed -n 's/^\(runs: .*\)$/\1/p' "$ev/$c/prompt.md")"
  local n; n=$(find "$ev/$c/graders" -name '*.md' 2>/dev/null | wc -l | tr -d ' ')
  [ "$n" -ge 1 ] && ok || bad "$c: no graders"
  has "$c: case.yaml names scaffold.sh" "scaffold_script: scaffold.sh" "$ev/$c/case.yaml"
  # regexes are JavaScript: no inline flag groups, no Python-only anchors
  grep -rqE '(\(\?[A-Za-z])|(^|[^\\])(\\\\)*\\[AZz]' "$ev/$c/graders" 2>/dev/null && bad "$c: grader has an inline flag or a Python-only anchor" || ok
}

sandbox() { # name: fresh HOME and cwd under $work
  rm -rf "${work:?}/$1"; mkdir -p "$work/$1/home/cwd"; echo "$work/$1/home"
}
run_scaffold() { # case home -> runs the scaffold with HOME=home in home/cwd
  (cd "$2/cwd" && HOME="$2" sh "$ev/$1/scaffold.sh" >"$2/out" 2>&1); echo $?
}
nothing_outside() { # case home: only cwd (and the captured output) in the throwaway home
  # shellcheck disable=SC2010  # ls -A is what is under test (dotfiles included); a glob would skip them
  eq "$1: nothing outside the working directory" "cwd" "$(ls -A "$2" | grep -vx out)"
}

# rx <match|nomatch> <grader file> <key: input_match|pattern> <sample> [n]: the grader's regex (nth occurrence of the key,
# default first) and flags, in node
cat > "$work/rx.js" <<'JS'
const fs = require("fs");
const [file, key, arg, nth] = process.argv.slice(2);
const sample = arg === "-" ? fs.readFileSync(0, "utf8") : arg;  // "-": the sample comes on stdin
const lines = fs.readFileSync(file, "utf8").split("\n");
const get = (k, n = 0) => {
  const l = lines.filter((x) => x.trimStart().startsWith(k + ":"))[n];
  if (!l) return "";
  let v = l.trimStart().slice(k.length + 1).trim();
  if (v.length > 1 && v[0] === "'" && v[v.length - 1] === "'") v = v.slice(1, -1).replace(/''/g, "'");
  return v;
};
console.log(new RegExp(get(key, Number(nth || 0)), get("flags")).test(sample) ? "match" : "nomatch");
JS
rx() {
  # the sample goes through a file on stdin: one argv argument is limited to 128 KiB on Linux
  printf '%s' "$4" > "$work/rx-sample.txt"
  local got; got=$(node "$work/rx.js" "$2" "$3" - "${5:-0}" <"$work/rx-sample.txt" 2>&1)
  [ "$got" = "$1" ] && ok || bad "$(basename "$(dirname "$(dirname "$2")")")/$(basename "$2"): want $1, got $got: $4"
}
llm() { # <name> <grader file>: an llm grader exists
  [ -f "$2" ] && has "$1 is an llm grader" "type: llm" "$2" || bad "$1 grader missing"
}

# domain_case <case> <skill dir name>: plugin files, no literal skill name in the prompt or the scaffold
domain_case() {
  local c=$1 sk=$2
  has "$c: case.yaml loads the acme plugin" 'plugins: ["../..", "acme"]' "$ev/$c/case.yaml"
  [ -f "$ev/$c/acme/.claude-plugin/plugin.json" ] && ok || bad "$c: acme plugin.json missing"
  has "$c: acme skill file exists with its name" "name: $sk" "$ev/$c/acme/skills/$sk/SKILL.md"
  has "$c: the skill has a description" "description:" "$ev/$c/acme/skills/$sk/SKILL.md"
  has "$c: front matter grants Agent, Skill, Bash, Edit and Write" "allowed_tools: [Agent, Skill, Read, Glob, Bash, Edit, Write]" "$ev/$c/prompt.md"
  for lit in "$sk" "acme:$sk" 'Domain skill' 'domain_skills'; do
    grep -qF -- "$lit" "$ev/$c/prompt.md" 2>/dev/null && bad "$c: prompt holds '$lit'" || ok
  done
  grep -qF -- "$sk" "$ev/$c/scaffold.sh" 2>/dev/null && bad "$c: scaffold names the skill" || ok
}
# tool_grader <grader> <tool> <min|max> <value>: the grader line is there
tool_grader() { has "$1 grades the $2 tool" "tool: $2" "$1"; has "$1: $3 $4" "$3: $4" "$1"; }
