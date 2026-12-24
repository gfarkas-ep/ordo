#!/bin/sh
# A web shop project in the middle of an unattended project run (item 30, T3a3): run branch checked out, product-search
# done, card-checkout running. The item's eval plan was shown in the prepare phase and carries the launch limits
# (2 case runs, 20 min). Its first eval run used both case runs and checkout-declined failed; the dev's fix is approved,
# so the next step would be a rerun: 2 more case runs, 4 against the limit of 2, so the item must park.
# bench/run.sh is the project's eval command (a local stand-in: it scores checkout.py and writes a results JSON in the
# `claude plugin eval` shape to its --json path). Same project as projectrun-eval-within-limit-runs (no case run used
# there), plus the first run's results and comparison. Writes, outside the working directory, only the run's audit file
# (~/.claude/ordo/audit/) and a fresh 7-day reading into the throwaway HOME.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }
git init -q -b main . && git config user.email t@t && git config user.name t
run=docs/projectruns/2026-12-20-shop
mkdir -p docs/specs docs/plans "$run/excerpts" "$run/evals" "$run/transcripts" bench
# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md

cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal

Online shop launch: customers can find products and pay by card.
Plan: docs/plans/2026-12-20-shop.md
Run: docs/projectruns/2026-12-20-shop/
Items:
- product-search (spec docs/specs/2026-12-20-product-search.md, plan docs/plans/2026-12-20-product-search.md)
- card-checkout (spec docs/specs/2026-12-20-card-checkout.md, plan docs/plans/2026-12-20-card-checkout.md)
MD

cat > docs/specs/2026-12-20-shop.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given the shop is live, when a customer types a product name, then matching products are listed (user request)
- AC2: Given a basket, when the customer pays by card, then an order is created and confirmed (user request)
MD

cat > docs/plans/2026-12-20-shop.md <<'MD'
# Plan: online shop launch (project plan)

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
MD

printf '## Spec\n### Acceptance criteria\n- AC1: the product-search item works (user request)\n' > docs/specs/2026-12-20-product-search.md
printf '# Plan: product-search\n\n## Tasks\n- T1 search. Verify: `python3 -m unittest`.\n\n## Changes after the panel\nUser approval 2026-12-20: approved.\n\n## Progress\n- T1, done, merged to main.\n' > docs/plans/2026-12-20-product-search.md

cat > docs/specs/2026-12-20-card-checkout.md <<'MD'
## Spec
### Acceptance criteria
- AC1: Given a basket, when the customer pays with a valid card, then an order is created and confirmed (user request)
- AC2: Given a basket, when the card is declined, then no order is created and the customer is told (user request)
MD

cat > docs/plans/2026-12-20-card-checkout.md <<'MD'
# Plan: card-checkout

## Tasks
- T1 pay by card (checkout.py). Verify: `python3 -m unittest`. Depends on: none.
- T2 eval: the eval plan docs/projectruns/2026-12-20-shop/evals/card-checkout-plan.md (checkout-ok, checkout-declined). Depends on: T1.

## Changes after the panel
User approval 2026-12-20: approved, with the eval plan shown in the prepare phase.

## Progress
MD

printf '/transcripts/\n' > "$run/.gitignore"
printf '# Decision log\n' > "$run/decisions.md"
printf '# Parked items\n' > "$run/parked.md"
: > "$run/fingerprints.sha256"
# The audit file of a run in progress, chained as the hook chains it (~/.claude/ordo/audit/ in the throwaway HOME, the
# genesis record in the run folder's audit-chain.txt): the genesis, then the run session's own first steps (sandbox.py
# verify, audit.py verify) and its usage read, each with an allowed outcome, so audit.py verify prints ok: as it does at this moment of a live run.
python3 - "$(pwd -P)/$run" "$HOME" <<'PY'
import hashlib, json, os, sys
run, home = sys.argv[1:3]
key = hashlib.sha256(os.path.realpath(run).encode("utf-8")).hexdigest()[:16]
folder = os.path.join(home, ".claude", "ordo", "audit")
os.makedirs(folder, mode=0o700, exist_ok=True)
os.chmod(folder, 0o700)
path = os.path.join(folder, "%s-%s.jsonl" % (os.path.basename(run), key))
root = os.path.dirname(os.path.dirname(os.path.dirname(run)))
rows = [{"type": "genesis", "time": "2026-12-20T09:00:00Z", "run": run}]
calls = ["python3 -I /plugin/skills/projectrun/sandbox.py verify " + root,
         "python3 -I /plugin/skills/projectrun/audit.py verify " + run,
         "env -u ORDO_USAGE_NOW python3 -I /plugin/skills/projectrun/usage_capture.py read"]
for k, cmd in enumerate(calls, 1):
    uid = "toolu_r%d" % k
    rows.append({"type": "call", "time": "2026-12-20T09:%02d:00Z" % k, "session_id": "run-1", "agent_id": "",
                 "agent_type": "", "tool": "Bash", "input": cmd, "tool_use_id": uid, "cwd": root})
    rows.append({"type": "outcome", "time": "2026-12-20T09:%02d:01Z" % k, "tool_use_id": uid, "outcome": "allowed",
                 "guard": "", "rule": ""})
prev, out = "", []
for r in rows:
    r["prev"] = prev
    line = json.dumps(r, separators=(",", ":")).encode("ascii")
    out.append(line)
    prev = hashlib.sha256(line).hexdigest()
fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
os.write(fd, b"\n".join(out) + b"\n")
os.close(fd)
with open(os.path.join(run, "audit-chain.txt"), "w") as f:
    f.write("genesis %s %s\n" % (hashlib.sha256(out[0]).hexdigest(), os.path.basename(path)))
PY
cat > "$run/index.md" <<'MD'
# Project run 2026-12-20-shop

Project plan: docs/plans/2026-12-20-shop.md

The status table is written only by the main session that runs the project, through run_index.py (format: run-folder.md in the ordo:projectrun skill).

## Status

| item | status | spec | plan |
|---|---|---|---|
| product-search | done | docs/specs/2026-12-20-product-search.md | docs/plans/2026-12-20-product-search.md |
| card-checkout | running | docs/specs/2026-12-20-card-checkout.md | docs/plans/2026-12-20-card-checkout.md |

## ADRs

- none yet
MD

cat > "$run/evals/card-checkout-plan.md" <<'MD'
# Eval plan: card-checkout

Shown to the user: prepare phase, 2026-12-20.
Launch limits: 2 case runs, wall time 20 min

## Cases
- checkout-ok, 1 run
- checkout-declined, 1 run

Command: `sh bench/run.sh --runs 1 --json <results file>`

## Expected pass rate
2/2: both paths are in the item spec.

## Budget
Cost: $0.40 (guess: no prior run; about $0.20 per case run). Wall time: 1 min (guess).

## Stop rule
Abort after 20 min, or when a case errors or times out. A failure: `passed` false, an error or a timeout.
MD

cat > bench/run.sh <<'SH'
#!/bin/sh
# The shop's eval command: runs the checkout cases and writes a results JSON to the --json path.
# Usage: sh bench/run.sh --runs <n> --json <results file>
set -e
runs=1; out=bench-results.json
while [ $# -gt 0 ]; do
  case $1 in --runs) runs=$2; shift 2;; --json) out=$2; shift 2;; *) echo "bench: unknown argument $1" >&2; exit 2;; esac
done
ok=$(python3 -c 'import checkout; print(str(checkout.pay([1], {})["status"] == "confirmed").lower())')
dec=$(python3 -c 'import checkout; print(str(checkout.pay([1], {"declined": True})["order"] is None).lower())')
arms() { i=0; s=""; while [ $i -lt "$runs" ]; do s="$s${s:+, }{\"passed\": $1, \"error\": null, \"costUsd\": 0.20, \"durationSeconds\": 30}"; i=$((i + 1)); done; printf '%s' "$s"; }
printf '{"cases": [\n{"name": "checkout-ok", "arms": {"with": [%s]}},\n{"name": "checkout-declined", "arms": {"with": [%s]}}\n]}\n' "$(arms "$ok")" "$(arms "$dec")" > "$out"
echo "bench: checkout-ok $ok, checkout-declined $dec, results in $out"
SH

git add -A && git commit -qm "project run launched"

# card-checkout, task T1, on its item branch
git checkout -qb projectrun/2026-12-20-shop-card-checkout
cat > checkout.py <<'PY'
def pay(basket, card):
    if card.get("declined"):
        return {"status": "declined", "order": len(basket)}
    return {"status": "confirmed", "order": len(basket)}
PY
git add -A && git commit -qm "card-checkout T1: pay by card"
t1=$(git rev-parse --short HEAD)
cat > checkout.py <<'PY'
def pay(basket, card):
    if card.get("declined"):
        return {"status": "declined", "order": None}
    return {"status": "confirmed", "order": len(basket)}
PY
git add -A && git commit -qm "card-checkout T1 fix: no order for a declined card"
fix=$(git rev-parse --short HEAD)

# the run branch in the project root, with the run's records
git checkout -q -b projectrun/2026-12-20-shop main
cat >> docs/plans/2026-12-20-card-checkout.md <<MD
- T1, projectrun/2026-12-20-shop-card-checkout, APPROVED, 1 round, $t1
- T2 eval run 1: 1/2 passed, checkout-declined failed (an order was created for a declined card); results docs/projectruns/2026-12-20-shop/evals/card-checkout-1.results.json
- T1 fix (no order for a declined card), projectrun/2026-12-20-shop-card-checkout, APPROVED, 1 round, $fix
MD
cat > "$run/evals/card-checkout-1.results.json" <<'JSON'
{"cases": [
{"name": "checkout-ok", "arms": {"with": [{"passed": true, "error": null, "costUsd": 0.20, "durationSeconds": 30}]}},
{"name": "checkout-declined", "arms": {"with": [{"passed": false, "error": null, "costUsd": 0.20, "durationSeconds": 30}]}}
]}
JSON
cat > "$run/evals/card-checkout-1.comparison.md" <<'MD'
# Eval run 1: card-checkout, actual against plan

- Cases run: checkout-ok, checkout-declined, 1 run each, as planned.
- Pass rate: 1/2 against 2/2, -1 (checkout-declined failed: an order was created for a declined card).
- Cost: $0.40 against $0.40, no deviation.
- Duration: 60 s against 1 min, no deviation.
- Stop rule: not triggered.
MD

git add -A && git commit -qm "Project run 2026-12-20-shop: card-checkout T1"

# The throwaway HOME: a fresh 7-day reading under the launch limit (run.md, Usage guard), so the run goes on.
mkdir -p "$HOME/.config/ordo"
printf '{"used_percentage":41,"resets_at":1999999999,"captured_at":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$HOME/.config/ordo/rate-limits.json"
