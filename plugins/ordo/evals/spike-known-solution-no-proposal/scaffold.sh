#!/bin/sh
# A small Python CLI in a git repo with a --verbose flag, and a CLAUDE.md that records the project type; no spike line. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
MD
git init -q -b main . && git config user.email t@t && git config user.name t
cat > cli.py <<'MD'
import argparse


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--verbose", action="store_true", help="print extra detail")
    args = parser.parse_args(argv)
    for step in ("load", "convert", "save"):
        print("progress: " + step)
        if args.verbose:
            print("detail: finished " + step)


if __name__ == "__main__":
    main()
MD
git add -A && git commit -qm init
