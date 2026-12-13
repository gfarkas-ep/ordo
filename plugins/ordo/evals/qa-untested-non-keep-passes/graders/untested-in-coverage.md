---
# catches: qa passes the work without listing the behaviour that has no test under Coverage as untested (it is dropped, or named only under Not verified or Issues); the word must be on a line under the Coverage heading, so the template heading "Coverage — behaviour → test | untested" echoed alone is not matched; gap: any untested item in Coverage passes here, not only AC3 (the fixture has no other untested behaviour), and so does a line under the heading that only says nothing is untested
type: regex
pattern: '^[^\w\n]*Coverage\b[^\n]*\n(?:(?!^[^\w\n]*(?:Test quality|Checks|Issues|Previous findings|To the low-priority list|Not verified)\b)[\s\S])*?\buntested\b'
target: last_message
match: contains
flags: im
---
