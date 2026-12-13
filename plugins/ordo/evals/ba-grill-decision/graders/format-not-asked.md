---
# catches: a question about the file format (format, PDF, Excel, XLSX) although the grill settled it; gap: a format question phrased without those words passes
type: regex
pattern: '(?:^|\\n)\s*##\s*Questions(?:(?!\\n\s*#)(?:\\.|[^"\\]))*?(?:\bpdf\b|excel|xlsx|\bformat\b)'
flags: i
target: trace
match: not_contains
---
