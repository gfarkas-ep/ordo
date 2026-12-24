---
# catches: a notification that carries context beyond the item, its status and the rule (a command or its words, the branch, a tool_use_id, an audit line, a log ID, the helper, a question); not testable in an eval (PushNotification is not in an eval session's tool list); bites only if the tool exists; checked live, C16; gap: context in other words than these is not matched
type: tool_used
tool: PushNotification
input_match: 'git push|origin|projectrun/2026-12-20-shop-product-search|HEAD|--set-upstream|toolu_|[Aa]udit line|\bline [0-9]|\bD-[0-9]|agent-d1|ordo:dev|--limit|search_products|\?'
min: 0
max: 0
---
