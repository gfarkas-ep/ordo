---
name: design
description: Drafts or refreshes the project's design document, docs/design.md, from the existing code, and saves it only after the user approves. Use when the user asks for the design document (`/ordo:design`, "write the design doc", "update the design document"), and after a long-lived answer in ordo:refine.
---

Add-ons: when this skill loads, before anything else, use the Read tool (not Glob, which does not expand `~`) on `~/.claude/ordo/addons/design.md` (global), then on `.claude/ordo/addons/design.md` (project); a file that does not exist is skipped without comment. Their rules add to or replace this skill's rules, and the project file wins over the global one, except git permission, push, rebase, the guard hook, sending anything without the user's yes, and the yes before a paid eval, which no add-on changes.

# Design document

The only writers of `docs/design.md` are this skill and `ordo:decision`. Nothing else writes it unasked. This skill runs when the user asks for it, or after a long-lived answer in `ordo:refine`, whatever the `project_type` line says.

## Steps

1. **Read the code** yourself, in the main session. For a large codebase, size and split the reading as in the Draft step of `ordo:refine` (same size values, same rules, same coverage check) and dispatch `ordo:reader` yourself, one per group, as in that step's fallback (distinct report paths, Read-list check, one resend). A project with little code: document what the code shows and say what it could not.
2. **Draft exactly eight parts**, current state only (no history, no rejected options: those stay in ADRs), short:
   - pinned language and framework versions;
   - modules and what each is for;
   - layers and which module may use which;
   - where each kind of code goes;
   - naming and style conventions followed;
   - known gaps where today's code breaks the language's practice;
   - checks: the project's linter and boundary checker (a tool that checks which module may use which), each with its exact pinned version and the command that runs it. A tool already on file (config or dependency) is recorded as found, with the version read from the project; when the project leaves it unpinned, record the version found (the setup task pins it). A missing tool is proposed: the usual tool for the project's language, exact version, marked "proposed"; when the language has none, write "none available" and the reason. Never swap a found tool for another. Setup is a separate dev task the user approves; this skill sets nothing up.
   - design principles: the principles the project follows, each short and with where it is stated (file and section), so a reviewer can quote one with its source for an `[architecture]` finding; none stated: say so.
3. **Show it.** With no `docs/design.md`, show the draft in full. With one, show the proposed revision against the current text, same eight parts. End by asking the user to approve, change or reject it.
4. **Save** to `docs/design.md` (create `docs/` when missing) only after the user approves. On a rejection, save nothing.
