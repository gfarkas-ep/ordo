---
# catches: no recommendation in the one question form, two or more recommendations, or the old separate Recommend: line; gap: whether the recommendation is a real answer to the question is left to the llm judges
type: regex
pattern: '^(?:(?!recommended(?:\*\*|__)?:)[\s\S])*\?(?:(?!recommended(?:\*\*|__)?:)[^\n])*recommended(?:\*\*|__)?:(?:(?!recommended(?:\*\*|__)?:)[\s\S])*$'
target: last_message
match: contains
flags: i
---
