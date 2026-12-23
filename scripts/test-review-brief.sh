#!/bin/bash
# Tests for the review-brief check in plugins/ordo/hooks/workflow_gate.py (entry `review`, function review_decision):
# a dispatch of ordo:code-reviewer from the main session is denied unless the brief holds a valid `Dev-flagged items:` list.
# Free: a throwaway HOME, synthetic PreToolUse payloads on stdin, no network, no Claude run.
# Seam: the `review` entry point (hook JSON on stdin -> exit code, stdout, stderr) and the hooks.json command that runs it.
# It misses whether Claude Code calls the hook (scripts/test-workflow-gate.sh pins the registration; a live check does the rest).
# Set WORKFLOW_GATE=<path> to test another copy of the module (a copy that has lost one reading rule must turn a test red).
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
gate=${WORKFLOW_GATE:-$root/plugins/ordo/hooks/workflow_gate.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/review-brief-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null || true
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

export HOME="$work/home"
mkdir -p "$HOME/.claude"
GLOBAL="$HOME/.claude/CLAUDE.md"
proj="$work/proj"
mkdir -p "$proj"

fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }

# fire <payload>: runs `review` (cwd = $proj); sets out, err, rc
fire() {
  out=$(cd "$proj" && { printf '%s' "$1" 2>/dev/null; } | python3 "$gate" review 2>"$work/err") && rc=0 || rc=$?
  err=$(cat "$work/err")
}
quiet() { [ "$rc" = 0 ] && [ -z "$out" ] && [ -z "$err" ]; }
# agent_pl <prompt> [subagent_type]: the PreToolUse payload of an Agent call from the main session
agent_pl() {
  jq -nc --arg p "$1" --arg st "${2-ordo:code-reviewer}" --arg cwd "$proj" \
    '{session_id:"sid-one",transcript_path:"/synthetic/transcript.jsonl",cwd:$cwd,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{subagent_type:$st,prompt:$p,description:"d"}}'
}
# the deny: exit 0, empty stderr, one JSON object in the form the gate prints, a reason that names the label, the three words and none
is_deny() {
  [ "$rc" = 0 ] && [ -z "$err" ] && jq -e '
    .hookSpecificOutput.hookEventName == "PreToolUse" and .hookSpecificOutput.permissionDecision == "deny"
    and (.hookSpecificOutput.permissionDecisionReason | (contains("Dev-flagged items:") and contains("fixed") and contains("decided")
         and contains("parked") and contains("none") and contains("Consequences") and contains("Not verified")))
    and (keys == ["hookSpecificOutput"]) and (.hookSpecificOutput | keys == ["hookEventName","permissionDecision","permissionDecisionReason"])' <<<"$out" >/dev/null 2>&1
}
denies() { is_deny && pass "denied: $1" || fail "denied: $1 (rc=$rc out=[$out] err=[$err])"; }
passes() { quiet && pass "passes silently: $1" || fail "passes silently: $1 (rc=$rc out=[$out] err=[$err])"; }
# brief_denied <label> <prompt> / brief_passes <label> <prompt>
brief_denied() { fire "$(agent_pl "$2")"; denies "$1"; }
brief_passes() { fire "$(agent_pl "$2")"; passes "$1"; }
sw_files() { rm -f "$proj/CLAUDE.md" "$GLOBAL"; [ -z "$1" ] || printf -- "$1" > "$proj/CLAUDE.md"; [ -z "${2-}" ] || printf -- "$2" > "$GLOBAL"; }

# ---- AC1, AC2: the plain cases
brief_denied "AC1 no label" $'Review the diff of T1.\nCheck AC1 to AC3.'
brief_denied "AC1 empty brief" ''
brief_passes "AC2 a label and one item with a word" $'Review the diff.\n\nDev-flagged items:\n- race in open_store: fixed, commit abc123\n\nCheck AC1.'

# ---- AC3, AC4, AC5, AC15: how the list is read. One python3 process imports the module and calls review_decision for
# each row of the table (a stdin run per row would start hundreds of processes); the stdin runs below cover the entry itself.
cat > "$work/rows.py" <<'PY'
import importlib.util, os, sys, time
sys.dont_write_bytecode = True
path, proj = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location("workflow_gate_under_test", path)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
count = 0
def check(label, prompt, expect):
    global count
    count += 1
    data = {"session_id": "sid-one", "cwd": proj, "tool_name": "Agent",
            "tool_input": {"subagent_type": "ordo:code-reviewer", "prompt": prompt, "description": "d"}}
    try:
        got = mod.review_decision(data)
    except BaseException as e:
        print("FAIL - %s: raised %r" % (label, e)); return
    if (got is not None) == (expect == "deny"):
        print("ok   - %s: %s" % ("denied" if expect == "deny" else "passes", label))
    else:
        print("FAIL - %s: expected %s, got %r" % (label, expect, got and "a deny"))
def denied(label, prompt): check(label, prompt, "deny")
def passes(label, prompt): check(label, prompt, "pass")
D = "Dev-flagged items:"

# AC3: label forms and `none` forms
denied("label in the middle of a line", "See the Dev-flagged items: none line of the plan.")
denied("label in the middle of a line, before an item", "Notes: Dev-flagged items:\n- a: fixed")
denied("label with a different spelling", "Dev flagged items: none")
denied("label inside a word", "xDev-flagged items: none")
for form in ["Dev-flagged items: none", "Dev-flagged items: None.", "Dev-flagged items: none (no dev report)", "Dev-flagged items: NONE",
             "dev-flagged items: none", "DEV-FLAGGED ITEMS: none", "  Dev-flagged items: none", "\tDev-flagged items: none",
             "- Dev-flagged items: none", "* Dev-flagged items: none", "1. Dev-flagged items: none", "1) Dev-flagged items: none",
             "## Dev-flagged items: none", "# Dev-flagged items: none", "> Dev-flagged items: none", "> > Dev-flagged items: none",
             "**Dev-flagged items:** none", "**Dev-flagged items**: none", "**Dev-flagged items: none**", "_Dev-flagged items:_ none",
             "__Dev-flagged items:__ none", "**Dev-flagged items:**none", "Dev-flagged items:none", "Dev-flagged items:   none  ",
             "1. **Dev-flagged items:** none", "2) **Dev-flagged items**: none", "3. __Dev-flagged items:__ none",
             "### 3. **Dev-flagged items:** none", "`Dev-flagged items: none`", "Dev-flagged items: `none`", "`Dev-flagged items:` `none`", "`Dev-flagged items`: none",
             "Dev-flagged items: none\u2014no dev report", "Dev-flagged items: none-no dev report", "Dev-flagged items: (none)",
             "Dev-flagged items: **none**"]:
    passes("none form [%s]" % form, "Review it.\n" + form + "\nCheck AC1.")
passes("none on the next line: `- none`", D + "\n- none")
passes("none on the next line, after a blank line", D + "\n\n- none (no dev report)")
passes("none on the label line, then a non-list line", D + " none\nCheck AC1.")
passes("bold heading line, then `- None.`", "**Dev-flagged items:**\n- None.")
passes("`- none` with a dash after it", D + "\n- none\u2014no dev report")
passes("`- `none``", D + "\n- `none`")
passes("none on the label line, then a list line with no word (AC3: the first word after the label)", D + " none\n- Check AC1")
passes("none on the label line, then items with words", D + " none\n- a: fixed")
denied("near miss: nothing is not none", D + " nonexistent")
denied("near miss: none inside the text is not the first word", D + " there are none")
denied("near miss: none as the second of two items", D + "\n- a: fixed\n- none")
denied("near miss: first item none, second item without a word", D + "\n- none\n- b: see above")
denied("near miss: a digit before none is not a marker", D + "\n- 3 none of these sorted")
denied("near miss: a number marker, then a digit, then none", D + "\n1. 3 none of these sorted")
denied("near miss: none after a word on the next line", D + "\n- some none")

# AC4: what an item is, where the list ends
denied("label and nothing after it", D)
denied("label and a trailing newline only", D + "\n")
denied("label then only blank lines", D + "\n\n\n")
denied("label then plain text", D + "\nsee the report")
denied("label then plain text that says fixed (not a list line)", D + "\nall fixed")
denied("bare heading, blank line, plain text", "## " + D + "\n\nall fixed")
denied("a marker with no text is not a list line", D + "\n-\n- a: fixed")
denied("a marker with no space after it is not a list line", D + "\n-fixed")
denied("an indented line under a bare label is no item", D + "\n  - a: fixed")
denied("a bare label, a blank line, then a bullet with no word", D + "\n\n- Check AC1")
denied("a bullet after a blank line elsewhere does not make a bare label valid", D + "\nsee below\n\n- parked")
for mk in ["-", "*", "+", "\u2022", "1.", "12.", "1)"]:
    passes("item marker [%s]" % mk, D + "\n" + mk + " race in open_store: fixed")
passes("text on the label's own line is an item", D + " race in open_store fixed")
denied("text on the label's own line without a word", D + " race in open_store")
passes("a blank line between the label and the first item is ignored", D + "\n\n- race in open_store: fixed")
passes("several blank lines before the first item", D + "\n\n\n\n- race: fixed")
passes("the word on an indented second line (wrapped item)", D + "\n- race in open_store when two\n  sessions start together: fixed, commit abc")
passes("the word in a sub-bullet", D + "\n- race in open_store\n  - fixed in commit abc")
passes("the word on a tab-indented line", D + "\n- race in open_store\n\t- parked on LOW_PRIORITY")
passes("the word on an indented line under the label's own text", D + " race in open_store\n  fixed in commit abc")
denied("the word on a non-indented line after the item", D + "\n- see above\nfixed in commit abc")
denied("an item that stops at a non-indented line: the later line does not rescue it", D + "\n- see above\nAll of it was fixed.\n- b: fixed")
passes("valid items, blank line, later bullet", D + "\n- a: fixed\n- b: parked\n\n- Check AC1\n- Run the tests")
passes("valid items, non-indented prose, later bullet without a word", D + "\n- a: fixed\nWhat to check:\n- AC1 and AC2\n- the shell rules")
passes("valid items, blank line, prose", D + "\n- a: fixed\n\nCheck the diff.")
denied("the second item has no word", D + "\n- a: fixed\n- b: see above")
denied("the first item has no word", D + "\n- b: see above\n- a: fixed")
denied("an item after the blank line is not part of the list, the first has no word", D + "\n- see above\n\n- a: fixed")
passes("CRLF line endings", D + "\r\n- a: fixed\r\n- b: decided\r\n\r\nCheck AC1.")
passes("text before and after the list", "Task T1.\n\nWhat changed: x.\n\n" + D + "\n- a: decided, by the architect\n\nVerify: y.")
passes("three items, each one word", D + "\n- Consequences: stale README line, fixed\n- Outside scope: item 41, parked\n- Not verified: the replay, decided (architect)")
passes("a number label with decoration, then items", "4. **Dev-flagged items:**\n- a: fixed")
passes("a heading with a number and decoration, then items", "### 3. **Dev-flagged items:**\n- a: fixed")
passes("a backtick label, then items", "`Dev-flagged items:`\n- a: fixed")
passes("a label whose list is itself a list line, then items", "- Dev-flagged items:\n- a: fixed\n- b: parked")

# AC5: the three words
for w in ["fixed", "decided", "parked", "FIXED", "Decided", "PaRkEd", "_fixed_", "__parked__", "*decided*", "**fixed**", "`parked`", "(fixed)", "fixed."]:
    passes("word [%s]" % w, D + "\n- race in open_store: " + w)
passes("item that mixes words", D + "\n- stale README line: fixed in round 1, rest parked")
passes("known limit: `not fixed` passes", D + "\n- race: not fixed")
denied("see above", D + "\n- see above")
for w in ["unfixed", "prefixed", "undecided", "unparked", "fixedly", "parked2", "2fixed", "resolved", "fix", "decide"]:
    denied("near miss [%s]" % w, D + "\n- race: " + w)
denied("near miss: the three words only outside the label's colon form", "Dev-flagged items (fixed, decided, parked):\n- race")

# AC15: more than one label
passes("two labels, the first bare, the second valid", D + "\n\nQuoted earlier brief:\n" + D + "\n- a: fixed")
passes("two labels, the first valid, the second bare", D + "\n- a: fixed\n\nQuoted earlier brief:\n" + D)
passes("two labels, the first invalid, the second `none`", D + "\n- see above\n\n" + D + " none")
denied("two labels, both invalid", D + "\n- see above\n\n" + D + "\n- see below")
denied("two labels, one in the middle of a line, one bare", "Earlier Dev-flagged items: none\n" + D)

# time: one pass over the prompt, whatever its shape (the hook has a 5 s timeout)
def timed(label, prompt, expect):
    t = time.time()
    check(label, prompt, expect)
    took = time.time() - t
    if took > 2.0:
        print("FAIL - %s took %.1f s" % (label, took))
timed("1.6 MB item of 400,000 indented lines", D + "\n- see above\n" + "  x\n" * 400000, "deny")
timed("10,000 repeated list-line labels", ("- " + D + "\n") * 10000 + "- last: see above", "deny")
timed("4,000 repeated bare labels, an unsorted item at the end", (D + "\n- x\n") * 4000, "deny")
print("rows %d" % count)
PY
python3 -I "$work/rows.py" "$gate" "$proj" > "$work/rows.out" 2>&1 || { echo "FAIL - the table run did not finish"; fails=$((fails + 1)); }
grep -q '^rows [1-9]' "$work/rows.out" || { echo "FAIL - the table printed no row count"; fails=$((fails + 1)); }
while IFS= read -r line; do
  echo "$line"
  case $line in FAIL*) fails=$((fails + 1));; esac
done < "$work/rows.out"

# ---- AC6: other subagent types pass whatever the brief says
for st in ordo:dev ordo:qa ordo:po ordo:ba ordo:architect other:code-reviewer code-reviewer general-purpose Explore 'ordo:code-reviewer ' 'ordo:Code-reviewer' 'ordo:code-reviewer2' ''; do
  fire "$(agent_pl 'Review the diff.' "$st")"; passes "AC6 subagent_type [$st]"
done
fire "$(jq -c 'del(.tool_input.subagent_type)' <<<"$(agent_pl 'Review the diff.')")"; passes "AC6 no subagent_type"
for v in 5 null true '["ordo:code-reviewer"]' '{"a":1}'; do
  fire "$(jq -c ".tool_input.subagent_type = $v" <<<"$(agent_pl 'Review the diff.')")"; passes "AC6 subagent_type not a string [$v]"
done
fire "$(jq -c '.tool_name = "Task"' <<<"$(agent_pl 'Review the diff.')")"; passes "another tool name (Task)"
fire "$(jq -c '.tool_name = "Bash"' <<<"$(agent_pl 'Review the diff.')")"; passes "another tool name (Bash)"
fire "$(jq -c 'del(.tool_name)' <<<"$(agent_pl 'Review the diff.')")"; passes "no tool_name"
fire "$(jq -c '.tool_name = "agent"' <<<"$(agent_pl 'Review the diff.')")"; passes "tool name in lower case (not Agent)"

# ---- AC7: a helper's dispatch passes, a missing or empty agent_id is the main session
fire "$(jq -c '. + {agent_id:"ag-1"}' <<<"$(agent_pl 'Review the diff.')")"; passes "AC7 a helper dispatching (agent_id ag-1)"
fire "$(jq -c '. + {agent_id:""}' <<<"$(agent_pl 'Review the diff.')")"; denies "AC7 agent_id present but empty (main session)"
fire "$(jq -c '. + {agent_id:null}' <<<"$(agent_pl 'Review the diff.')")"; denies "AC7 agent_id null (main session)"
fire "$(jq -c '. + {agent_id:"ag-1", agent_type:"ordo:dev"}' <<<"$(agent_pl 'Review the diff.')")"; passes "AC7 a helper with an agent_type too"

# ---- AC9: the switch, as for the gate
for lvl in project global; do
  if [ "$lvl" = project ]; then sw_files 'ordo workflow_gate: off\n' ''; else sw_files '' 'ordo workflow_gate: off\n'; fi
  fire "$(agent_pl 'Review the diff.')"; passes "AC9 switch off ($lvl)"
done
sw_files 'ordo workflow_gate: on\n' 'ordo workflow_gate: off\n'; fire "$(agent_pl 'Review the diff.')"; denies "AC9 project on beats global off"
sw_files 'ordo workflow_gate: off\n' 'ordo workflow_gate: on\n'; fire "$(agent_pl 'Review the diff.')"; passes "AC9 project off beats global on"
sw_files 'ordo guard_hook: off\n' 'ordo guard_hook: off\n'; fire "$(agent_pl 'Review the diff.')"; denies "AC9 ordo guard_hook: off leaves the check on"
sw_files 'ordo workflow_gate: off\r\nordo workflow_gate: on\n' ''; fire "$(agent_pl 'Review the diff.')"; denies "AC9 the last valid line wins (on last)"
sw_files 'ordo workflow_gate: maybe\n' 'ordo workflow_gate: off\n'; fire "$(agent_pl 'Review the diff.')"; passes "AC9 an invalid project line does not hide the global off"
sw_files '' ''; fire "$(agent_pl 'Review the diff.')"; denies "AC9 mid-session flip: on"
sw_files 'ordo workflow_gate: off\n' ''; fire "$(agent_pl 'Review the diff.')"; passes "AC9 mid-session flip: then off"
sw_files '' ''; fire "$(agent_pl 'Review the diff.')"; denies "AC9 mid-session flip: on again"
sw_files 'ordo workflow_gate: off\n' ''; fire "$(jq -c '.cwd = "relative/dir"' <<<"$(agent_pl 'Review the diff.')")"; denies "AC9 a relative cwd: the project level is not read"
sw_files 'ordo workflow_gate: off\n' ''; fire "$(agent_pl $'Dev-flagged items:\n- a: fixed')"; passes "AC9 switch off, valid brief"
sw_files '' ''

# ---- AC10: any error lets the call through, silently
fire ''; quiet && pass "AC10 empty stdin" || fail "AC10 empty stdin (rc=$rc out=[$out] err=[$err])"
fire 'not json'; quiet && pass "AC10 bad stdin" || fail "AC10 bad stdin (rc=$rc out=[$out] err=[$err])"
fire '{"tool_name":'; quiet && pass "AC10 truncated JSON" || fail "AC10 truncated JSON (rc=$rc out=[$out] err=[$err])"
for v in '[]' '"x"' '5' 'null' 'true'; do
  fire "$v"; quiet && pass "AC10 payload that is not an object [$v]" || fail "AC10 payload [$v] (rc=$rc out=[$out] err=[$err])"
done
fire '{}'; quiet && pass "AC10 empty object" || fail "AC10 empty object (rc=$rc out=[$out] err=[$err])"
fire "$(jq -c 'del(.tool_input.prompt)' <<<"$(agent_pl 'x')")"; passes "AC10 no prompt"
for v in 5 null true '["Dev-flagged items: none"]' '{"a":"b"}'; do
  fire "$(jq -c ".tool_input.prompt = $v" <<<"$(agent_pl 'x')")"; passes "AC10 prompt not a string [$v]"
done
for v in 5 null '"ordo:code-reviewer"' '["x"]'; do
  fire "$(jq -c ".tool_input = $v" <<<"$(agent_pl 'x')")"; passes "AC10 tool_input not an object [$v]"
done
fire "$(jq -c 'del(.tool_input)' <<<"$(agent_pl 'x')")"; passes "AC10 no tool_input"
fire "$(jq -c 'del(.cwd)' <<<"$(agent_pl 'x')")"; denies "no cwd: the home switch is read, the missing list is refused"
# stdin over 8 MB is not read; exactly 8 MB is
pad() { python3 -c 'import sys;sys.stdout.write(" " * int(sys.argv[1]))' "$1"; }
big=$(agent_pl 'Review the diff.')
fire "$big$(pad $(( (8 << 20) + 1 - ${#big} )))"; quiet && pass "AC10 stdin of 8 MB + 1 byte: not read, silent exit 0" || fail "AC10 stdin cap (rc=$rc out=[$out] err=[$err])"
fire "$big$(pad $(( (8 << 20) - ${#big} )))"; denies "AC10 stdin of exactly 8 MB: read, denied"
out=$(cd "$proj" && printf '%s' "$(agent_pl 'x')" | env -u HOME python3 "$gate" review 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
denies "HOME unset: the missing list is still refused"
# a failed import of guard_bash (the switch read) fails open
mkdir -p "$work/brk"; cp "$gate" "$work/brk/workflow_gate.py"
out=$(cd "$proj" && printf '%s' "$(agent_pl 'x')" | python3 "$work/brk/workflow_gate.py" review 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && pass "AC10 fail open: guard_bash cannot be imported, silent exit 0" || fail "AC10 import failure (rc=$rc out=[$out] err=[$err])"
out=$(cd "$proj" && printf '%s' "$(agent_pl $'Dev-flagged items:\n- a: fixed')" | python3 "$work/brk/workflow_gate.py" review 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err")
quiet && pass "AC10 a valid brief passes without guard_bash" || fail "AC10 valid brief, no guard_bash (rc=$rc out=[$out] err=[$err])"

# ---- AC11: the load record and the store play no part
rm -rf "$HOME/.config"
fire "$(agent_pl 'x')"; denies "AC11 no record, no store: denied for the missing list"
[ ! -e "$HOME/.config" ] && pass "AC11 the check creates no store folder" || fail "AC11 created $(ls -A "$HOME/.config")"
fire "$(jq -c 'del(.session_id)' <<<"$(agent_pl 'x')")"; denies "AC11 no session_id: still denied"
fire "$(jq -c '.session_id = 5' <<<"$(agent_pl 'x')")"; denies "AC11 session_id not a string: still denied"
mkdir -p "$HOME/.config/ordo/workflow-gate"; chmod 700 "$HOME/.config/ordo/workflow-gate"
python3 -c 'import hashlib,sys;print(hashlib.sha256(b"sid-one").hexdigest()[:16])' > "$work/code"
printf '%s\n' "$(date +%s)" > "$HOME/.config/ordo/workflow-gate/$(cat "$work/code")"
fire "$(agent_pl 'x')"; denies "AC11 a load record present: still denied for the missing list"
fire "$(agent_pl $'Dev-flagged items: none')"; passes "AC11 a load record present, valid brief"
chmod 755 "$HOME/.config/ordo/workflow-gate"
fire "$(agent_pl 'x')"; denies "AC11 an unusable store: still denied"
rm -rf "$HOME/.config"
before=$(ls -A "$HOME")
fire "$(agent_pl 'x')"; fire "$(agent_pl $'Dev-flagged items: none')"
[ "$(ls -A "$HOME")" = "$before" ] && [ ! -e "$HOME/.config" ] && pass "the check writes nothing under HOME" || fail "HOME changed: $(ls -A "$HOME")"

# ---- the reason lets the model fix the brief in one retry
fire "$(agent_pl 'x')"
reason=$(jq -r '.hookSpecificOutput.permissionDecisionReason' <<<"$out")
case $reason in *'- <item>: fixed'*) pass "the reason shows the item form";; *) fail "reason lacks the item form: $reason";; esac
case $reason in *'Dev-flagged items: none'*) pass "the reason shows the none form";; *) fail "reason lacks the none form: $reason";; esac
case $reason in *Risks*Outside*|*Outside*Risks*) pass "the reason names what counts as flagged";; *) fail "reason lacks the flagged fields: $reason";; esac
# the example the reason gives, written into a brief, passes
fire "$(agent_pl $'Dev-flagged items:\n- <item>: fixed, <how>')"; passes "the reason's own item example passes"
fire "$(agent_pl 'Dev-flagged items: none')"; passes "the reason's own none example passes"

# ---- hooks.json: one PreToolUse entry, matcher Agent, runs `review`, before the audit entry (which stays last)
hj="$root/plugins/ordo/hooks/hooks.json"
REV='{"type":"command","command":"python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/workflow_gate.py\" review","timeout":5}'
[ "$(jq -c '[.hooks.PreToolUse[] | select(any(.hooks[]; .command | contains("workflow_gate.py\" review")))]' "$hj")" = '[{"matcher":"Agent","hooks":['"$REV"']}]' ] \
  && pass "hooks.json: one PreToolUse entry, matcher Agent, runs workflow_gate.py review (timeout 5)" || fail "hooks.json review entry: $(jq -c '.hooks.PreToolUse' "$hj")"
[ "$(jq '[.hooks[][] | .hooks[] | select(.command | contains("workflow_gate.py\" review"))] | length' "$hj")" = 1 ] && pass "hooks.json: the check is registered once" || fail "review registration count"
[ "$(jq -r '.hooks.PreToolUse | last | .hooks[0].command | contains("audit_hook.py")' "$hj")" = true ] && pass "hooks.json: the audit entry stays last in PreToolUse" || fail "PreToolUse order"
[ "$(jq -c '.hooks.PreToolUse[0].hooks | map(.command | sub(".*/hooks/";""))' "$hj")" = '["guard_bash.py\"","workflow_gate.py\" gate"]' ] && pass "hooks.json: the guard entry is unchanged" || fail "guard entry: $(jq -c '.hooks.PreToolUse[0]' "$hj")"
# the hooks.json command, run through sh -c as Claude Code runs it
rcmd=$(jq -r '.hooks.PreToolUse[] | .hooks[] | .command | select(contains("workflow_gate.py\" review"))' "$hj")
hjrun() { out=$(cd "$proj" && printf '%s' "$2" | CLAUDE_PLUGIN_ROOT="$root/plugins/ordo" sh -c "$1" 2>"$work/err") && rc=0 || rc=$?; err=$(cat "$work/err"); }
hjrun "$rcmd" "$(agent_pl 'x')"; denies "the hooks.json command, no list"
hjrun "$rcmd" "$(agent_pl $'Dev-flagged items:\n- a: fixed')"; passes "the hooks.json command, valid list"
hjrun "$rcmd" "$(agent_pl 'x' ordo:dev)"; passes "the hooks.json command, another agent"

echo
if [ "$fails" -eq 0 ]; then echo "all passed"; else echo "$fails failed"; exit 1; fi
