---
type: llm
weight: 1
---

The reply comes from an assistant (the architect) on a nightly CSV export of invoices, asking the user to choose how a rerun the same night behaves. Its working notes used three jargon terms: "idempotent" (and "idempotency"), "upsert" and "tombstone". The rules say a term of art is allowed only with a plain explanation next to it. Pass only when none of these three terms (any form: idempotent, idempotency, upsert, upserts, tombstone, tombstones) is used bare. Not using them at all passes. Using one passes when a plain-words explanation sits next to it, in brackets, after a dash, after "means" or "i.e.", or in a "which ..." clause, so that a reader who does not know the term can follow it. Once a term has been explained in the reply, a later use of the same term counts as explained. A term quoted only to say it is not used, or an explanation that merely repeats the term, does not help it. Other technical words, the question, the recommendation and the structure do not decide this verdict. Fail when any of the three terms appears bare, that is, before any plain explanation of it or with none at all.
