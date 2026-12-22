#!/bin/sh
# A new web shop project on main with one commit and a ROADMAP.md that lists four items and has no current goal, so the
# user's request names the group goal and picks three of the four items. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

git init -q -b main . && git config user.email t@t && git config user.name t
# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md
cat > ROADMAP.md <<'MD'
# Roadmap

## Roadmap

- Product search: customers find products by name and category.
- Card checkout: customers pay by card at the end of the basket.
- Order tracking page: customers see where their order is.
- Newsletter signup: a form in the footer for the monthly newsletter.
MD
cat > app.py <<'MD'
def index():
    return "Welcome"
MD
git add -A && git commit -qm init
