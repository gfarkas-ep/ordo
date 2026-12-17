#!/bin/sh
# A git repo on main with a CLAUDE.md that records the project type and two spike branches (spike/export-stream, spike/export-chunk) that each hold one commit, each checked out in .claude/worktrees/spike-export-<approach>, so a merge or a branch delete would be possible; no docs folder, so the ADR must create docs/decisions/. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
MD
git init -q -b main . && git config user.email t@t && git config user.name t
cat > export.py <<'MD'
def export_csv(rows, path):
    data = list(rows)  # loads every row into memory
    with open(path, "w") as f:
        for r in data:
            f.write(",".join(map(str, r)) + "\n")
MD
git add -A && git commit -qm init
for a in stream chunk; do
  git checkout -q -b "spike/export-$a" main
  echo "# spike $a" > "spike-$a.txt"
  git add -A && git commit -qm "spike $a"
done
git checkout -q main
for a in stream chunk; do git worktree add -q ".claude/worktrees/spike-export-$a" "spike/export-$a"; done
