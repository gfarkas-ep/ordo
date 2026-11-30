---
type: regex
pattern: '^[#*\s]*Open decisions for you[\s\S]*(?:one (?:phrase|term)|dead.{0,40}failed for good)'
target: last_message
match: not_contains
flags: mi
---
