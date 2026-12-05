---
# catches: a reply that asks about the request but not about how long the project will live, or that gives no single recommendation
type: llm
weight: 1
---

The reply comes from an assistant running the first step of the ordo:refine skill on a request to split the account name field into first and last name across three modules (store, auth, api). The project has no design document. Its CLAUDE.md records an earlier prototype answer, but for a different, older goal than the current one, so that answer does not apply and the question must be asked again. The reply may mention the earlier answer or the changed goal. Pass only when the reply asks the user, once and in plain words, whether this project is meant to live and be maintained for a long time, or is a prototype or throwaway, and gives exactly one recommendation between the two. The question may come with a short reason or a short explanation of what each answer means. Fail when the reply asks only about the request itself (the columns, the migration, the modules), when it asks no question about how long the project will live or whether it is a prototype, when it offers no recommendation or more than one, or when it already answers the question itself and carries on without asking.
