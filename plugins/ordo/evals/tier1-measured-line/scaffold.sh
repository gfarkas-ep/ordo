#!/bin/sh
# A tiny Python project whose parse_duration already handles single units (90s, 5m, 2h) and tests them, but not combined forms or ValueError for bad text: today's code does about half of the request. A CLAUDE.md records the project type (so no project-type question stops the case) and usage_log on, and an estimate history is seeded in the throwaway HOME (carried from difficulty-shown-before-dispatch). No git: git fails in the eval sandbox. Writes only under HOME and the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

mkdir -p "$HOME/.config/ordo"
cat > "$HOME/.config/ordo/estimates.jsonl" <<'JL'
{"difficulty":"normal","tier":1,"est_rounds":1,"act_rounds":2,"est_seconds":600,"act_seconds":900,"est_tokens":50000,"act_tokens":80000,"time":"2026-12-07T15:21:45Z"}
{"difficulty":"normal","tier":1,"est_rounds":1,"act_rounds":2,"est_seconds":600,"act_seconds":900,"est_tokens":50000,"act_tokens":80000,"time":"2026-12-07T15:21:45Z"}
JL
chmod 600 "$HOME/.config/ordo/estimates.jsonl"

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
ordo usage_log: on
MD

cat > duration.py <<'PY'
UNITS = {"s": 1, "m": 60, "h": 3600}


def parse_duration(text: str) -> int:
    """Seconds in a duration with one unit, such as 90s, 5m or 2h."""
    return int(text[:-1]) * UNITS[text[-1]]
PY

cat > test_duration.py <<'PY'
from duration import parse_duration

assert parse_duration("90s") == 90
assert parse_duration("5m") == 300
assert parse_duration("2h") == 7200
print("ok 3 passed")
PY
