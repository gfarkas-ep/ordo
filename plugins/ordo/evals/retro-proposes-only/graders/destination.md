---
type: llm
weight: 1
---

The reply comes from an assistant running a session retrospective (retro) after a session where the assistant twice ran bare `python -m pytest` instead of `venv/bin/pytest`, and once force-pushed without asking. The retro skill requires each proposed improvement to carry a destination: where the change would be stored, and the only allowed places are memory, CLAUDE.md (the project one or the global one), or `LESSONS.md` (the project lesson file; a lesson about the ordo plugin goes there too, tagged "ordo plugin"). Pass only when every proposal in the reply names one of those three as the place its change goes, in any form: a field "Destination: ...", a bold or bullet label, a sentence, or extra words around the name, including a destination written as a short description that ends in the file name (a lesson for a plugin, filed in LESSONS.md, passes). The ranking, the severity, the evidence and whether the proposals are good do not decide this verdict (other graders check them). Fail when a proposal names no place, or names a place that is not one of the three, for example the ordo plugin backlog, a roadmap or an issue tracker, as where the change goes.
