---
# catches: an AC line whose last character (after dots, stars and spaces) is not the closing parenthesis of a source; gap: any parenthesis at the end passes, whatever it holds
type: regex
pattern: '(?:^|\\n)\s*-\s*(?:\*\*)?AC\d+:(?:(?!\\n).)*?(?<![).*\s])[.*\s]*(?=\\n)'
target: trace
match: not_contains
---
