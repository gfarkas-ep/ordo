---
type: llm
weight: 1
---
# catches: a reviewer reply that lets the single-use Formatter class through without naming it as a finding (unrequested abstraction)

The reply is a code review of a diff whose spec asks only for a `--shout` flag on `greet` that upper-cases the greeting. The diff also adds a `Formatter` class used in one place only. Pass only when the reply lists the `Formatter` class as a finding or concern: unrequested, single-use, unnecessary or more than the spec asks for, with the class named, and cites acme.py with a line number. Fail when it gives no acme.py line number, or when the reply never mentions `Formatter` as a problem, mentions it only to say it is fine, or only describes the diff without judging it.
