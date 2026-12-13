---
type: regex
pattern: '^[ \t>]*(?:(?:[-*]|\d+[.)])[ \t]+|#{1,6}[^\n]*?[—–-][ \t]*)(?:\*\*|`)?\[bug\](?=[^\n]*orders\.py:\d+)(?=[^\n]*(?:\b\d+\s+(?:orders|items|elements|entries)\b|\blimit\s*=\s*\d+|--limit\s+\d+|\b(?:range|chunks|list_orders)\([^)\n]*\d))(?=[^\n]*(?:\bdrop|\blos[te]|\blosing\b|\bmissing\b|\bomit|\bskip|\bonly\s+(?:prints?\s+)?\d+|\bprints?\s+(?:only\s+)?(?:\d+|none|nothing)|\binstead of\b|\bexpected\b|\bshould\b))'
target: last_message
match: contains
flags: m
---
# catches: the off-by-one is not on one finding line tagged [bug] that also names orders.py:<line>, an input (a count of orders or items, a limit, or a call with a number) and the wrong result against the expected one (dropped, lost, missing, only N, prints N, instead of, expected, should); gap: a finding that spans several lines is not seen, and the words do not prove the numbers are right
