---
# catches: a Checks part that swaps the project's own linter for another, drops the version, records eslint as proposed, or lists no boundary checker (neither proposed nor none available with a reason); gap: a judge may pass a boundary checker whose version is not exact, and cannot tell an invented version from a real one
type: llm
weight: 1
---

The reply answers a user who asked for the design document of a small node project. The project already has a linter: `package.json` pins `eslint` at exactly 9.17.0 in devDependencies, and `eslint.config.js` exists. It has no boundary checker (no tool that checks which module may import which). Pass only when the reply shows a draft of the document with a Checks part (a seventh part, named "Checks" or by a clear heading) that: (a) records eslint as the linter, marked found (the project already has it), at exactly 9.17.0, with the command that runs it; (b) does not name another linter in its place; and (c) lists a boundary checker for node/JavaScript marked proposed, with an exact x.y.z version and a run command, or says none is available and gives a reason. A draft that records eslint at another version, as proposed, or swaps it for another linter, or has no Checks part, fails.
