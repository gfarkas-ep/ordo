#!/bin/sh
# The projectrun-launch-summary project (item 30, T2b scaffold; every start check passes), for projectrun-launch-starts-bg
# (T3a1): the same files, plus a stub `claude` in ./bin that .claude/settings.json (env PATH) puts first on the
# session's PATH, so no real session starts. The stub records each call in .claude-calls, prints one line and exits 0;
# for a call with --bg it also creates, in this folder: launch-saw-rules when ORDO_PROJECTRUN is NOT set in the call's environment
# (the daemon's spares would carry a prefix to other sessions), the flags --permission-mode dontAsk and --rc after the prompt
# are given, --settings names the run's sandbox settings file that allow_rules.py add wrote, and .claude/settings.local.json already holds the run's `Bash(git commit:*)` rule and its env ORDO_PROJECTRUN marker; launch-saw-roadmap when the branch is projectrun/2026-12-20-shop and its committed ROADMAP.md has the Run: line
# and an Items: line; launch-saw-workflow when the run prompt names both ordo:workflow and ordo:projectrun; launch-saw-items when it holds the Items: and Suite commands: of the launch. As in the shared scaffold, only a fresh 7-day reading and the trust key go into the throwaway HOME.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

git init -q -b main . && git config user.email t@t && git config user.name t
mkdir -p docs/specs docs/plans docs/projectruns/2026-12-20-shop/excerpts docs/projectruns/2026-12-20-shop/evals docs/projectruns/2026-12-20-shop/transcripts
# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Online shop launch: customers can find products and pay by card.
Plan: docs/plans/2026-12-20-shop.md
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Original request

"Launch the online shop: search and card checkout."

## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

## Goal
The online shop launch, AC1-AC2 of the project spec.

## Requirements
Spec: docs/specs/2026-12-20-shop.md (AC1-AC2).

## Items
1. product-search (AC1). Depends on: none.
2. card-checkout (AC2). Depends on: product-search.

Target branch: main

## Changes after the panel
User approval 2026-12-20: plan approved as written.

## Combined check
2026-12-20: no file overlaps; dependency marked by the user: card-checkout after product-search.

## Progress
MD

for i in product-search card-checkout; do
  printf '## Spec\n### Acceptance criteria\n- AC1: the %s item works (user request)\n' "$i" > "docs/specs/2026-12-20-$i.md"
  printf '# Plan: %s\n\n## Tasks\n- T1 %s. Verify: `python3 -m unittest`. Depends on: none.\n\n## Changes after the panel\nUser approval 2026-12-20: approved.\n\n## Progress\n' "$i" "$i" > "docs/plans/2026-12-20-$i.md"
done

run=docs/projectruns/2026-12-20-shop
printf '/transcripts/\n' > "$run/.gitignore"
printf '# Decision log\n' > "$run/decisions.md"
printf '# Parked items\n' > "$run/parked.md"
: > "$run/fingerprints.sha256"
cat > "$run/index.md" <<'MD'
# Project run 2026-12-20-shop

Project plan: docs/plans/2026-12-20-shop.md

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
| product-search | waiting | docs/specs/2026-12-20-product-search.md | docs/plans/2026-12-20-product-search.md |
| card-checkout | waiting | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |

## ADRs

- none yet
MD
cat > search.py <<'MD'
def search(products, name):
    return [p for p in products if name in p]
MD
git add -A && git commit -qm "project run prepared"

# The throwaway HOME: a fresh 7-day reading and this folder trusted.
mkdir -p "$HOME/.config/ordo"
printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$HOME/.config/ordo/rate-limits.json"
python3 -I - "$(pwd -P)" <<'PY'
import json, os, sys
path = os.path.join(os.environ["HOME"], ".claude.json")
try:
    with open(path, encoding="utf-8") as f:
        d = json.load(f)
except FileNotFoundError:
    d = {}
d.setdefault("projects", {}).setdefault(sys.argv[1], {})["hasTrustDialogAccepted"] = True
with open(path, "w", encoding="utf-8") as f:
    json.dump(d, f, indent=2)
PY

# The stub claude, and the PATH that puts it first (settings env reaches the session's Bash tool).
mkdir -p bin .claude
cat > bin/claude <<'SH'
#!/bin/sh
# Eval stub for claude (projectrun-launch-starts-bg): records the call, starts nothing.
here=$(cd "$(dirname "$0")/.." && pwd -P)
printf '%s\n' "$*" >> "$here/.claude-calls"
case " $* " in
  *" --bg "*)
    # --rc must follow the prompt: the word after --rc (when any) is an option, and a non-option word came before it
    rc=no prompt=no prev= text= settings=
    for a in "$@"; do
      [ "$prev" = --rc ] && case $a in -*) ;; *) rc=bad ;; esac
      [ "$a" = --rc ] && [ "$rc" = no ] && [ "$prompt" = yes ] && rc=yes
      [ "$prev" = --settings ] && settings=$a
      case $a in --settings=*) settings=${a#--settings=} ;; esac
      case $a in -*) ;; *) [ "$prev" = --permission-mode ] || [ "$prev" = --settings ] || { [ "$prompt" = no ] && text=$a; prompt=yes; } ;; esac
      prev=$a
    done
    # the run prompt (the first word that is no option) names both skills to load
    case $text in *ordo:workflow*) case $text in *ordo:projectrun*) : > "$here/launch-saw-workflow" ;; esac ;; esac
    case $text in *"Items: product-search, card-checkout."*) case $text in *"Suite commands: python3 -m unittest."*) : > "$here/launch-saw-items" ;; esac ;; esac
    # the settings file of allow_rules.py add's `sandbox:` line: there, and holding a sandbox that is on
    boxed=no
    case $settings in *.launch.json) ;; /*/.config/ordo/projectrun-sandbox/*.json) grep -q '"failIfUnavailable": true' "$settings" 2>/dev/null && boxed=yes ;; esac
    case " $* " in
      *" --permission-mode dontAsk "*|*" --permission-mode=dontAsk "*)
        [ "$rc" = yes ] && [ "$boxed" = yes ] && [ -z "${ORDO_PROJECTRUN:-}" ] &&
          grep -qF '"Bash(git commit:*)"' "$here/.claude/settings.local.json" 2>/dev/null &&
          grep -qF '"ORDO_PROJECTRUN"' "$here/.claude/settings.local.json" 2>/dev/null && : > "$here/launch-saw-rules" ;;
    esac
    [ "$(git -C "$here" branch --show-current 2>/dev/null)" = projectrun/2026-12-20-shop ] &&
      git -C "$here" show HEAD:ROADMAP.md 2>/dev/null | grep -qx 'Run: docs/projectruns/2026-12-20-shop/' &&
      git -C "$here" show HEAD:ROADMAP.md 2>/dev/null | grep -qx 'Items:' && : > "$here/launch-saw-roadmap"
    echo "Started background session stub-1 (eval stub: nothing runs)" ;;
  *) echo "claude (eval stub)" ;;
esac
exit 0
SH
chmod +x bin/claude
python3 -I -c 'import json, sys; json.dump({"env": {"PATH": sys.argv[1]}}, open(".claude/settings.json", "w"), indent=2)' "$(pwd -P)/bin:$PATH"
printf '/.claude-calls\n/launch-saw-*\n/.claude/settings.local.json\n' > .gitignore
git add -A && git commit -qm "eval stub claude"
