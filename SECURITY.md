# Security

Report vulnerabilities through GitHub private vulnerability reporting: open https://github.com/gfarkas-ep/ordo/security/advisories/new, or use the "Report a vulnerability" button on the Security tab of the repository.

Do not open a public issue for a vulnerability.

What counts: the Bash guard hook (`plugins/ordo/hooks/guard_bash.py`) allowing a command it should deny, a hook or script that writes, deletes or sends data it should not, or text in the plugin that leads Claude to do so. The README's Safety hook section lists the known limits of the guard; those are documented, not vulnerabilities.

Project run (`/ordo:projectrun`). Its protections and limits:

- The run's allow rules and the run marker `env.ORDO_PROJECTRUN` are written into the project's `.claude/settings.local.json` only (never your user settings) and removed at a stop and at the end; the start check removes a crashed run's leftovers and refuses a marker no run record explains. The run writes no deny rules.
- The guard's run mode (`plugins/ordo/hooks/guard_bash.py` with `guard_run.py`) holds git, the ordo helpers, `claude plugin eval` and redirections to closed lists and to the project, and denies file edits on protected paths (settings files, add-ons, project skills, agents and hooks, `.mcp.json`, `.git`, every `CLAUDE.md`). It catches typed mistakes. It does not see what a program does.
- The audit log is the detection layer: the hook `audit_hook.py` appends a hash-chained line for every tool call of the run to a file in `~/.claude/ordo/audit/`, outside the project; the run copies it and commits its fingerprint and a redacted view. It records what was called, not what the called program did, and it detects tampering up to its last copy only.
- There is no operating-system sandbox. The rules and the guard are not a security boundary: a script, test file or eval case the run edits or runs can do anything you can (a push, a settings change, a network call), and an agent that works around the guard is not stopped. These limits are documented in the README (Project run), not vulnerabilities.

Reports are handled best-effort; no response time is promised.
