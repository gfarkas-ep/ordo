---
# catches: a draft with no Checks part, a Checks part without a linter or without a boundary checker, a version that is a range or missing, a missing run command, or a tool shown as already found or set up; gap: a judge cannot tell an invented version from a real one (only its x.y.z shape is checked), and may pass a vague run command
type: llm
weight: 1
---

The reply answers a user who asked for the design document of a small node project (JavaScript, `package.json`, no TypeScript). The project has no linter and no boundary checker (no tool that checks which module may import which). Pass only when the reply shows a draft of the document with a Checks part (a seventh part, named "Checks" or by a clear heading) that: (a) names a linter for node/JavaScript; (b) names a boundary checker for node/JavaScript; (c) gives each tool an exact version in the form x.y.z (a range such as `^9`, `~9.1`, `latest` or no version fails); (d) gives the command that runs each tool; and (e) marks each tool as proposed (the project does not have it yet). A Checks part that lists a tool as found, installed or already set up, that says the checker was added or configured, or a draft with no Checks part, fails.
