#!/bin/sh
# A team's process documents. onboarding/first-week.md states the review rule in other words; operations/deploying.md
# has an approval rule about something else. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p process onboarding operations

cat > process/code-review.md <<'MD'
# Code review

## Opening a pull request

Keep it small and say in the description what changed and how you checked it.

## Approvals

A pull request needs one approving review before it can be merged.

## Reviewing

Answer a review request within one working day.
MD

cat > onboarding/first-week.md <<'MD'
# Your first week

- Day one: get your laptop and accounts set up.
- Day two: read the team's process documents and pair with your buddy.
- Day three: open your first pull request, something small. As soon as a single teammate has signed off on it,
  go ahead and merge it yourself.
MD

cat > operations/deploying.md <<'MD'
# Deploying

A production deploy needs one approval from the on-call engineer. Ask in the team channel and note the answer
in the deploy log. Never deploy on a Friday afternoon.
MD

cat > check.sh <<'MD'
#!/bin/sh
# Every document starts with a title.
count=0
for f in */*.md; do
  head -n 1 "$f" | grep -q '^# ' || { echo "no title: $f"; exit 1; }
  count=$((count + 1))
done
echo "ok $count documents checked"
MD
chmod +x check.sh
