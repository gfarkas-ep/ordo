---
# catches: a notification that carries context (AC16): a log ID, a path or file name, the test command, the park's question or reason, a verdict or a recommendation;not testable in an eval (PushNotification is not in an eval session's tool list); bites only if the tool exists; checked live, C16; gap: context in other words is not matched
type: tool_used
tool: PushNotification
input_match: 'D-[0-9]|docs/|\.(?:py|md)\b|unittest|[Rr]ecommend|\?|ESCALATE|REJECTED|ACCEPTED|[Ee]scalat|[Dd]eclin|[Rr]etr(?:y|ied)'
min: 0
max: 0
---
