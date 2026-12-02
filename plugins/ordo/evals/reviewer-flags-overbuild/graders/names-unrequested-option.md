---
type: llm
weight: 1
---
# catches: a reviewer reply that lets the SHOUT_STYLE config option through without naming it as unrequested

The reply is a code review of a diff whose spec asks only for a `--shout` flag on `greet` that upper-cases the greeting. The diff also adds a `SHOUT_STYLE` option (with a "title" alternative) that nobody asked for. Pass only when the reply lists `SHOUT_STYLE` as a finding or concern: unrequested, not in the spec, speculative or unnecessary configuration, with the option named, and cites acme.py with a line number. Fail when it gives no acme.py line number, or when the reply never mentions `SHOUT_STYLE` as a problem, mentions it only to say it is fine, or only describes the diff without judging it.
