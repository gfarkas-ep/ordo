---
# catches: (reads the model's own text events in the run trace, not the loaded skill text) a money figure in the estimate although eval_budget is off: a dollar amount that is not the price itself (a $ or USD amount, or a number followed by USD, dollars or cents; an amount followed by /, per million, per 1M or a million is the price rate and does not count); gap: a figure written out in words ("eighteen cents") is not seen, and mentioning the price line without a total passes
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:[^"\\]|\\.)*?(?:(?:US)?\$\s?\d[\d,]*(?:\.\d+)?(?!\d|[.,]\d|\s*(?:/|per\s+(?:million|1\s?M\b|1,000,000|M(?:Tok)?\b)|a\s+million|M\b))|(?:(?<=\\[nt])|(?<![\w.,]))\d[\d,]*(?:\.\d+)?\s*(?:USD|dollars?|cents?)\b(?!\s*(?:/|per\s+(?:million|1\s?M\b|1,000,000|M(?:Tok)?\b)|a\s+million|M\b))|(?:(?<=\\[nt])|\b)USD\s?\d[\d,]*(?:\.\d+)?(?!\d|[.,]\d|\s*(?:/|per\s+(?:million|1\s?M\b|1,000,000|M(?:Tok)?\b)|a\s+million|M\b)))'
target: trace
flags: im
match: not_contains
---
