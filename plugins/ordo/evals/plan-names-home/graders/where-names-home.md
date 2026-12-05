---
# catches: a plan whose Tasks section (from the Tasks heading to the next h1 or h2) does not name adapters/http, the home only docs/design.md reveals; adapters/http in the Approach, Risks or any other section does not count; gap: a Tasks heading deeper than the plan's h1 or h2 sections is not seen, and the name may appear in a task's prose instead of its where line
type: regex
pattern: '#+[ \t]+Tasks\b(?:(?!\n#{1,2}[ \t])[\s\S])*?adapters/http(?![\w-])'
target:
  source: file
  path: docs/plans/2026-12-01-report-fetch-url.md
match: contains
---
