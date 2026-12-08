#!/bin/sh
# A tiny Python project (textutil.py, its test, a CLAUDE.md with usage_log on) and a seeded estimate history in the throwaway HOME. No git: git fails in the eval sandbox. Writes only under HOME and the run's working directory.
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

cat > textutil.py <<'PY'
def shout(text: str) -> str:
    return text.upper()
PY

cat > test_textutil.py <<'PY'
from textutil import shout

assert shout("hi") == "HI"
print("ok 1 passed")
PY
