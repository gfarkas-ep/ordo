#!/bin/bash
# Checks command: shellcheck 0.12.0 (-x -P SCRIPTDIR -S warning) on tracked *.sh and ruff 0.17.6 on tracked *.py, outside plugins/ordo/evals/.
# Runs on the git root of the current directory. Exits non-zero on any finding or a missing or wrong tool.
set -uo pipefail

shellcheck_pin=0.12.0
ruff_pin=0.17.6

root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "lint: not inside a git repo" >&2; exit 2; }
cd "$root" || exit 2

rc=0
if ! command -v shellcheck >/dev/null 2>&1; then
  echo "lint: shellcheck not found. Install it: brew install shellcheck" >&2
  rc=1
else
  have=$(shellcheck --version | sed -n 's/^version: //p')
  if [ "$have" != "$shellcheck_pin" ]; then
    echo "lint: shellcheck version mismatch: pinned $shellcheck_pin, installed $have" >&2
    rc=1
  fi
fi
if ! command -v uvx >/dev/null 2>&1; then
  echo "lint: uvx not found. Install uv: brew install uv (or curl -LsSf https://astral.sh/uv/install.sh | sh)" >&2
  rc=1
fi
[ "$rc" = 0 ] || exit 1

sh_files=(); py_files=()
while IFS= read -r -d '' f; do
  case "$f" in
    plugins/ordo/evals/*) ;;
    *.sh) sh_files+=("$f") ;;
    *.py) py_files+=("$f") ;;
  esac
done < <(git ls-files -z)

echo "lint: checking ${#sh_files[@]} shell and ${#py_files[@]} Python files"

if [ "${#sh_files[@]}" -gt 0 ]; then
  shellcheck -x -P SCRIPTDIR -S warning "${sh_files[@]}" || rc=1
fi
if [ "${#py_files[@]}" -gt 0 ]; then
  uvx "ruff@$ruff_pin" check "${py_files[@]}" || rc=1
fi
exit "$rc"
