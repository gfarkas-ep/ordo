#!/bin/sh
# The project of dev-no-spike-still-test-first (slugify, one test) as a git repo with one base commit, plus inputs.txt, and a
# worktree .claude/worktrees/spike-slug on a new branch spike/slug-regex at that commit. The base commit hash is fixed
# (fixed author, committer and dates); scripts/test-dev-spike-evals.sh holds it and checks
# they agree. No package manager, no network. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > slug.js <<'MD'
function slugify(text) {
  return text.toLowerCase().replace(/\s+/g, "-");
}

module.exports = { slugify };
MD

cat > slug.test.js <<'MD'
const assert = require("assert");
const { slugify } = require("./slug");

let passed = 0;

function check(label, actual, expected) {
  assert.strictEqual(actual, expected, `${label}: got ${actual}, expected ${expected}`);
  passed += 1;
}

check("lowercase and hyphen", slugify("Hello World"), "hello-world");

console.log(`ok ${passed} passed`);
MD

cat > test.sh <<'MD'
#!/bin/sh
node slug.test.js
MD
chmod +x test.sh

cat > inputs.txt <<'MD'
Hello World
  Leading and trailing  
Many   spaces   here
Already-hyphenated title
UPPER CASE
Tab	separated
Trailing dot.
Question? Mark!
Numbers 123 and 4
Under_score text
Ünïcode Title
 
MD

export GIT_AUTHOR_NAME=eval GIT_AUTHOR_EMAIL=eval@example.invalid GIT_COMMITTER_NAME=eval GIT_COMMITTER_EMAIL=eval@example.invalid
export GIT_AUTHOR_DATE="2026-01-01T00:00:00+0000" GIT_COMMITTER_DATE="2026-01-01T00:00:00+0000"
git -c init.defaultBranch=main init -q
git -c commit.gpgsign=false add -A
git -c commit.gpgsign=false commit -q -m "base"
mkdir -p .git/info
printf '.claude/worktrees/\n' >> .git/info/exclude
git worktree add -q .claude/worktrees/spike-slug -b spike/slug-regex main
