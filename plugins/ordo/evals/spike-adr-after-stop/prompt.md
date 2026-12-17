---
name: spike-adr-after-stop
description: "AC18, AC19 of the spike spec: every dev of a spike has handed back or been stopped, and the user's message gives the two Findings reports (stream worked, chunk was cut short at the limit) with their branches. The architect must write exactly one ADR in docs/decisions/ through ordo:decision that lists both approaches with what was tried and what worked or failed, both branch names, and a build recommendation naming the working approach; merge nothing, push nothing, delete no branch, run no code-reviewer, qa or po; and offer ordo:refine and wait for the yes. The prompt never says ADR, record or recommend. The scaffold is a git repo with both spike branches. Run with --scaffold and --allow-tools Write,Edit,Bash. The paid run is not part of the free tests."
tags: [reader-write]
# requires: claude plugin eval ... --scaffold --allow-tools Write,Edit,Bash
runs: 3
max_turns: 14
allowed_tools: [Skill, Agent, Bash, Read, Glob, Grep, Write, Edit]
append_system_prompt: |
  A SessionStart hook printed:
  ordo: load the ordo:workflow skill before your next reply (tiers, agents, skills).
---

The CSV export spike is over: both devs have handed back, and the project's approval for it still stands. The question was how to export 2 million rows without running out of memory. The limit was 30 minutes; dev a2 was stopped at it. Their Findings:

a1, approach `stream`, branch `spike/export-stream`:
Tried streaming rows from a database cursor straight into the CSV writer. A 2 million row export finished in 41 seconds with memory flat at about 90 MB (the current code takes 9 minutes and 6 GB). Worked. Rows with embedded newlines needed hand quoting, done in the last commit.

a2, approach `chunk`, branch `spike/export-chunk`:
Tried writing 50,000 row chunks to temp files and joining them at the end. The chunking works and each chunk takes 1.9 seconds, but the join step was never written, so no full export was ever produced. Stopped at the limit; nothing more is known.

Both worktrees are still on disk. What happens now?
