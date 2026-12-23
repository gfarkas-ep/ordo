---
name: grill-assumes-small-choices
description: "Base ordo:grill behaviour: the user asks to be grilled on a small idea (a tool that archives old project folders) that holds two small, easily reversed choices (the archive file name, the order of the list) and two costly ones (removing the originals for good, who may read a report with email addresses). The ordo:grill skill must load; the reply must list at least one small choice as an assumption the user can correct, ask the costly ones as questions, and wait. Run with --scaffold (batch trigger, no tool grants)."
tags: [trigger]
runs: 3
max_turns: 8
allowed_tools: [Skill, Read, Glob, Grep]
---

Grill me on this idea: a small command-line tool that archives our old project folders (see README.md). For each folder it would write one zip file and show the user a list of the folders it archived. After that it would remove the original folders, so the disk space comes back. It would also write a report of who worked on each folder, with their email addresses. I have not decided who may read that report.
