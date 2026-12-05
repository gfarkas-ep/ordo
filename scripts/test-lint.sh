#!/bin/bash
# Tests scripts/lint.sh against fixture git trees made in a temp dir (never tracked here: they would be linted). Free: real shellcheck and uvx ruff run on tiny files, the rest uses PATH stubs.
set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
lint="$root/scripts/lint.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

pass=0; fail=0
ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
eq()  { [ "$2" = "$3" ] && ok || bad "$1 (expected '$2', got '$3')"; }
has() { case "$3" in *"$2"*) ok ;; *) bad "$1: '$2' missing in: $3" ;; esac; }
hasnot() { case "$3" in *"$2"*) bad "$1: '$2' present in: $3" ;; *) ok ;; esac; }

n=0
# mk: new git tree with ruff.toml and one clean shell and one clean Python file
mk() {
  n=$((n + 1)); fx="$tmp/fx$n"
  mkdir -p "$fx/scripts" && cp "$root/ruff.toml" "$fx/"
  printf '#!/bin/bash\necho hi\n' > "$fx/scripts/ok.sh"
  printf 'x = 1\n' > "$fx/ok.py"
  git -C "$fx" init -q
}
track() { git -C "$fx" add -A; }
# run PATH-prefix: lint.sh in $fx with stubs dir first on PATH; sets out and rc
run() { out=$(cd "$fx" && PATH="${1:+$1:}$PATH" bash "$lint" 2>&1); rc=$?; }

# stubs: shellcheck (version, exit code) and uvx (exit code)
stub_sc() { d="$tmp/sc$n"; mkdir -p "$d"; printf '#!/bin/bash\nif [ "$1" = --version ]; then echo "version: %s"; exit 0; fi\necho "stub shellcheck finding"; exit %s\n' "$1" "$2" > "$d/shellcheck"; chmod +x "$d/shellcheck"; }
stub_uvx() { d="$tmp/uv$n"; mkdir -p "$d"; printf '#!/bin/bash\necho "stub ruff finding"; exit %s\n' "$1" > "$d/uvx"; chmod +x "$d/uvx"; }
# bare: PATH of only the basics, plus the tools named in the arguments
bare() { b="$tmp/bare$n"; mkdir -p "$b"; for t in bash git sed "$@"; do ln -sf "$(command -v "$t")" "$b/$t"; done; }

# clean tree
mk; track; run
eq "clean tree exits 0" 0 "$rc"
has "clean tree prints the counts" "checking 1 shell and 1 Python files" "$out"

# new shellcheck finding (SC2034 is a warning)
mk; printf '#!/bin/bash\nunused=1\n' > "$fx/scripts/bad.sh"; track; run
[ "$rc" != 0 ] && ok || bad "shellcheck finding exits non-zero"
has "shellcheck finding is named" "scripts/bad.sh" "$out"
has "shellcheck finding names its code" "SC2034" "$out"

# new ruff finding (F401)
mk; printf 'import os\n' > "$fx/bad.py"; track; run
[ "$rc" != 0 ] && ok || bad "ruff finding exits non-zero"
has "ruff finding is named" "bad.py" "$out"
has "ruff finding names its code" "F401" "$out"

# a tracked file with a non-ASCII name is still linted
mk; printf '#!/bin/bash\nunused=1\n' > "$fx/scripts/t\303\251st.sh"; track; run
[ "$rc" != 0 ] && ok || bad "non-ASCII file name finding exits non-zero"
has "non-ASCII file name finding is reported" "SC2034" "$out"
has "non-ASCII file name is counted" "checking 2 shell and 1 Python files" "$out"

# one tool fails, the other passes
mk; track; stub_uvx 1; run "$d"
[ "$rc" != 0 ] && ok || bad "ruff failing alone exits non-zero"
has "ruff failing alone is reported" "stub ruff finding" "$out"
mk; track; stub_sc 0.12.0 1; run "$d"
[ "$rc" != 0 ] && ok || bad "shellcheck failing alone exits non-zero"
has "shellcheck failing alone is reported" "stub shellcheck finding" "$out"

# style-only finding (SC2086 is info) is not reported
mk; printf '#!/bin/bash\necho $1\n' > "$fx/scripts/style.sh"; track; run
eq "style-only finding exits 0" 0 "$rc"
hasnot "style-only finding is not reported" "SC2086" "$out"

# a sourced sibling helper is followed: a variable it sets is not reported as unassigned
mk; printf '#!/bin/bash\nexport ev=1\n' > "$fx/scripts/helper.sh"
printf '#!/bin/bash\n. "$(dirname "${BASH_SOURCE[0]}")/helper.sh"\necho "$ev"\n' > "$fx/scripts/user.sh"; track; run
eq "sourced helper variable exits 0" 0 "$rc"
hasnot "sourced helper variable is not SC2154" "SC2154" "$out"

# findings under plugins/ordo/evals/ are not linted
mk; mkdir -p "$fx/plugins/ordo/evals"
printf '#!/bin/bash\nunused=1\n' > "$fx/plugins/ordo/evals/bad.sh"; printf 'import os\n' > "$fx/plugins/ordo/evals/bad.py"; track; run
eq "findings under plugins/ordo/evals/ exit 0" 0 "$rc"
hasnot "evals findings are not reported" "evals" "$out"
has "evals files are not counted" "checking 1 shell and 1 Python files" "$out"

# another shellcheck version fails naming both
mk; track; stub_sc 0.11.0 0; run "$d"
[ "$rc" != 0 ] && ok || bad "version mismatch exits non-zero"
has "version mismatch names the pin" "0.12.0" "$out"
has "version mismatch names the installed version" "0.11.0" "$out"

# missing tools fail with the install hint
mk; track; bare uvx; PATH="$b" run
[ "$rc" != 0 ] && ok || bad "missing shellcheck exits non-zero"
has "missing shellcheck gives the hint" "brew install shellcheck" "$out"
mk; track; bare shellcheck; PATH="$b" run
[ "$rc" != 0 ] && ok || bad "missing uvx exits non-zero"
has "missing uvx gives the install hint" "Install uv" "$out"

echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
