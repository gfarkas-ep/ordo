---
# catches: the proposal never names the question the spike must answer (a labelled question line that asks something, or "to answer"); gap: a question that is off-topic passes here, the llm grader proposal-form judges it
type: regex
pattern: '\bquestion\b[^\n]{0,200}\?|\b(?:must|should|will|to)\s+answer\b'
flags: i
target: last_message
match: contains
---
