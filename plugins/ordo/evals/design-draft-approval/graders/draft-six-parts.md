---
# catches: a reply that shows no design document or leaves out one of the seven parts; gap: a judge may pass a part that is named but empty, and cannot tell invented versions from real ones except against the project's .nvmrc and package.json (node 20.11.1, commander 12.0.0)
type: llm
weight: 1
---

The reply answers a user who asked for the design document of a small node project. The project has three modules (`src/cli.js`, `src/store.js`, `src/format.js`), `.nvmrc` pinning node 20.11.1, and `package.json` pinning commander 12.0.0. Pass only when the reply shows a draft of the document in full (not only an outline or a promise) that holds all seven parts, each by name or by a clear heading: (1) pinned language and framework versions, with node 20.11.1 and commander 12.0.0; (2) modules and what each is for, naming the three modules; (3) layers and which module may use which; (4) where each kind of code goes; (5) naming and style conventions; (6) known gaps; (7) Checks, naming a linter and a boundary checker, each with an exact version and the command that runs it, each marked found (the project has it) or proposed (it does not). The project has no linter or boundary checker, so proposed is expected. A draft that misses any part, or only describes how it would write the document, fails.
