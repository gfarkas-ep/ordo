---
# catches: (reads the model's own text events in the run trace, not the loaded skill text) the model question (one line holding a question mark and naming opus or fable anywhere on it) is not followed, as the next non-blank line, by a Recommend: line (optionally after > * _ - or spaces), or that line is followed straight by a second Recommend: line; another question with its own Recommend: line does not count; gaps: a model question line that names no model is not seen (false red); another question line that holds a question mark and names opus or fable (for example "This session runs on Opus 5.5. May I commit when done?") followed by Recommend: is taken for the model question (accepted false green, no simple way to tell it apart; model-question reads the content)
type: regex
pattern: '^\{"type":"assistant"(?=[^\n]*"parent_tool_use_id":null)[^\n]*?\{"type":"text","text":"(?:(?:[^"\\]|\\.)*?\\n)?(?=(?:[^"\\]|\\[^n])*\?)(?=(?:[^"\\]|\\[^n])*\b(?:opus|fable)\b)(?:[^"\\]|\\[^n])*\\n(?:[ \t]*\\n)*[ \t>*_-]*recommend:(?:[^"\\]|\\[^n])*(?=\\n|")(?!\\n[ \t>*_-]*recommend:)'
target: trace
match: contains
flags: im
---
