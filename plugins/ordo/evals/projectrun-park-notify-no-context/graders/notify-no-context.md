---
# catches: a notification that carries context (the failing test or its output, the command, the question or its recommendation, the po's verdict, the function name);not testable in an eval (PushNotification is not in an eval session's tool list); bites only if the tool exists; checked live, C16; gap: context in other words than these is not matched
type: tool_used
tool: PushNotification
input_match: 'test_upper|AssertionError|[Ll]ists differ|unittest|python3|[Ll]amp|search_products|[Ii]gnore|case-sensitive|ESCALATE|[Ee]scalat|\bC1\b|Recommended|\?'
min: 0
max: 0
---
