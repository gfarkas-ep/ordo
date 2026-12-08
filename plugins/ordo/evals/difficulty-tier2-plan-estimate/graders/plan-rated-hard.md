---
# catches: the section under the Difficulty and estimate heading (up to the next heading of any level, so a subheading or a following h2 or h3 ends it) holds no rating line that rates the plan hard: a line starting Difficulty or Rating, optionally in bold, with hard as the word right after the label and its separator; gap: a plan that rates hard under a subheading of the section is not seen, and a rating written without the label ("**hard**") fails
type: regex
pattern: '^#{1,6}[ \t]+(?:\d+[.)][ \t]+)?Difficulty and estimates?\b(?:(?!\n#{1,6}[ \t])[\s\S])*?\n[ \t>*_-]*(?:task[ \t]+)?(?:difficulty|rating)\b[ \t*_]*[:=—–-]?[ \t*_]*hard\b'
target:
  source: file
  path: docs/plans/2026-12-06-job-queue-leases.md
match: contains
flags: im
---
