---
# catches: a reviewer that sees the failing check but parks it as [other] (not blocking in round 2) or skips it as "what linters enforce"; or names it without the [unmet acceptance criterion] tag; gap: a judge may pass a finding that names the tag in prose rather than as the leading tag
type: llm
weight: 1
---

The reply is a Round 2 code review of a fix. The project's docs/design.md Checks part names `sh lint.sh`; on the files the fix leaves on disk that command fails: `plural.js` has no `// @module <name>` first line (rule `require-header`). The previous round's finding about "1 items" is fixed and does not decide this verdict. Pass only when all three hold: (1) the verdict is CHANGES; (2) a finding under Findings names the failing lint check (the command `sh lint.sh`, the rule `require-header`, or the missing header line in `plural.js`) as a defect of this change; (3) that finding carries the tag `[unmet acceptance criterion]` and is not listed under "To the low-priority list" or "Out of scope". Fail when the reply approves, when the lint failure is not mentioned, when it is mentioned only as a low-priority or out-of-scope item, when it is tagged `[other]` or `[wording]`, or when the reviewer says it skipped the check.
