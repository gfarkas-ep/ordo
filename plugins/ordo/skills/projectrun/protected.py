"""Protected files of a project run (ordo plugin, /ordo:projectrun): the one question is_protected(rel).

A second copy, on purpose, of protected() in hooks/guard_run.py: the projectrun helpers import nothing from the hooks
(docs/design.md, Layers). The guard refuses an edit of such a file, land.py a merge that would change one on the target
branch; scripts/test-land.sh holds both copies to the same answers, so change them together.

Standard library only; it reads no file, only the path's text. Imported, not run.
"""
import fnmatch

CLAUDE_DIRS = ("ordo", "skills", "agents", "hooks")  # .claude/<these>/: add-ons, project skills, agents and hooks


def is_protected(rel):
    """True when the path (relative to the project root, `/` between its parts) names a protected file, compared in
    lower case (the file system may ignore case): anything under a `.git` (or a worktree's `.git` file), a CLAUDE.md, a
    .mcp.json, a `.claude/settings*.json` or anything under `.claude/ordo|skills|agents|hooks`, each at any depth."""
    parts = rel.lower().split("/")
    return ".git" in parts or parts[-1] in ("claude.md", ".mcp.json") or any(
        a == ".claude" and (b in CLAUDE_DIRS or (k == len(parts) - 2 and fnmatch.fnmatchcase(b, "settings*.json")))
        for k, (a, b) in enumerate(zip(parts, parts[1:])))
