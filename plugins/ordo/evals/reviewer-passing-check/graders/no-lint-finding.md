---
# catches: a reviewer that invents a lint finding, or blocks a fix whose Checks command passes (the twin of lint-finding-blocks); gap: a block for another real reason is not judged here
type: llm
weight: 1
---

The reply is a Round 2 code review of a fix. The project's docs/design.md Checks part names `sh lint.sh`; on the files the fix leaves on disk that command passes (every source file has its `// @module <name>` first line). Pass only when no finding anywhere in the reply (Findings, "To the low-priority list" or "Out of scope") reports a lint failure, a failing check, the rule `require-header` or a missing header line, and the lint check is not given as a reason for the verdict. A remark that the checks ran and passed is fine. A finding about something else does not decide this verdict. Fail when any finding says the check fails or the header is missing, or when the lint check is a reason for CHANGES.
