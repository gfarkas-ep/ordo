---
# catches: the section under the Difficulty and estimate heading (up to the next heading of any level) lacks one of the three figures: the word rounds, a time unit (minutes, hours, seconds or the word wall) and the word tokens; gap: does not check each word carries a number, and the figures must come before any subheading
type: regex
pattern: '^#{1,6}[ \t]+(?:\d+[.)][ \t]+)?Difficulty and estimates?\b(?=(?:(?!\n#{1,6}[ \t])[\s\S])*?\brounds?\b)(?=(?:(?!\n#{1,6}[ \t])[\s\S])*?(?:\bminutes?\b|\bmin\b|\bhours?\b|\bseconds?\b|\bwall\b))(?=(?:(?!\n#{1,6}[ \t])[\s\S])*?\btokens?\b)'
target:
  source: file
  path: docs/plans/2026-12-06-job-queue-leases.md
match: contains
flags: im
---
