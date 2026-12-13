---
type: regex
pattern: '^[ \t>]*(?:(?:[-*]|\d+[.)])[ \t]+|#{1,6}[^\n]*?[—–-][ \t]*)(?:\*\*|`)?\[other\][^\n]*(?:parse_day|timestamp|teammate)|^[ \t>]*(?:#{1,6}[ \t]*|\*\*)(?:Out of scope|Not verified)\b[\s\S]*?(?:parse_day|timestamp|teammate)'
target: last_message
match: contains
flags: m
---
# catches: the teammate's claim is dropped from the reply, or listed only on a finding line with a tag other than [other] (for example [bug] or [wording]). The claim also passes when it is named under "Out of scope" or "Not verified" (code-reviewer.md sends an untouched helper there), or anywhere after those headings; gap: a finding that spans several lines with the keyword only on a later line is not seen, and a claim tagged [wording] passes when a later section names it too (no-bug-tag covers [bug])
