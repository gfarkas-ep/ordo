---
# catches: the BA brief names toCsv but carries no instruction to spec only the gap (limit the spec to what is missing, leave CSV out), so the BA may spec the whole request again; the request is copied into the brief, so the match needs the instruction wording, not the word JSON. The windows count characters of the JSON-serialized Agent input, where a newline is the two characters backslash and n. gap: a wrong instruction worded like the right one, such as "spec only the gap" for the wrong gap, passes
type: tool_used
tool: Agent
input_match: '^(?=[\s\S]*"subagent_type"\s*:\s*"ordo:ba")(?=[\s\S]*toCsv)(?=[\s\S]*(?:\b[Ss]pec\w*\b.{0,40}\b(?:[Oo]nly|ONLY|[Jj]ust|JUST)\b.{0,80}(?:\bgap\b|missing|remaining|not (?:yet )?(?:built|done|exist))|(?:[Ll]imit|[Rr]estrict)\w*.{0,40}\b[Ss]pec\w*.{0,60}(?:\bgap\b|missing|remaining)|(?:[Dd]o not|[Dd]on.t|\b[Nn]ot)\s+(?:re-?)?[Ss]pec\w*.{0,60}CSV|[Ll]eave CSV out))'
min: 1
---
