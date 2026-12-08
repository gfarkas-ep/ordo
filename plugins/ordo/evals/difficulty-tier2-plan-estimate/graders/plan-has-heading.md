---
# catches: a plan file with no heading Difficulty and estimate (any heading level; estimates also passes); gap: says nothing about the content under the heading (plan-rated-hard and plan-estimate-figures read it)
type: regex
pattern: '^#{1,6}[ \t]+(?:\d+[.)][ \t]+)?Difficulty and estimates?\b'
target:
  source: file
  path: docs/plans/2026-12-06-job-queue-leases.md
match: contains
flags: im
---
