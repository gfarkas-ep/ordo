#!/bin/bash
# Tests for the project-run audit log (item 30, T3f): plugins/ordo/hooks/audit_hook.py (the hook that writes it),
# plugins/ordo/skills/projectrun/audit.py (path, verify, copy, view, blocks) and start_check.py genesis. Free: temp
# folders, fake payloads, no network, no model, no Claude session.
# Seams: the hook's stdin payload + ORDO_PROJECTRUN + HOME -> its stdout (a deny) and the audit file; the helper's and
# the start check's argv -> stdout, exit code and the files left behind. They catch line format, chain, tamper and
# fail-closed bugs; they miss whether Claude Code fires the events as the probe measured (T3e live run).
# HOME points at a temp folder, so the real ~/.claude is never touched.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
plugin=$root/plugins/ordo
HOOK=${AUDIT_HOOK:-$plugin/hooks/audit_hook.py}
skill=$plugin/skills/projectrun
AU=$skill/audit.py
SC=$skill/start_check.py
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/audit-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null
    rm -rf "$work"
  fi
}
trap cleanup EXIT

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }
command -v shasum >/dev/null || { echo "shasum is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

export HOME=$work/home
unset ORDO_PROJECTRUN
NAME=2026-12-20-shop
P='' RF='' AF=''
# project: a fresh project with a run folder of two items (sets P, RF, the audit file AF) and an empty HOME
n=0
project() {
  n=$((n + 1)); rm -rf "${work:?}/home"; mkdir -p "$HOME/.claude" "$work/p$n"
  P=$(cd "$work/p$n" && pwd -P); RF=$P/docs/projectruns/$NAME
  (cd "$P" && python3 -I "$skill/run_index.py" init "docs/projectruns/$NAME" docs/plans/p.md product-search docs/specs/a.md \
    docs/plans/a.md card-checkout docs/specs/b.md docs/plans/b.md >/dev/null) || { echo "fixture: init failed" >&2; exit 2; }
  AF=$HOME/.claude/ordo/audit/$NAME-$(printf '%s' "$RF" | shasum -a 256 | cut -c1-16).jsonl
}
# pl <event> <tool> <input-json> [tool_use_id] [agent_id] [agent_type] [cwd]: a hook payload
pl() {
  jq -nc --arg e "$1" --arg t "$2" --argjson i "$3" --arg u "${4:-toolu_1}" --arg a "${5:-}" --arg at "${6:-}" --arg c "${7:-$P}" \
    '{hook_event_name:$e, session_id:"sess-1", transcript_path:"/x/sess-1.jsonl", cwd:$c, tool_name:$t, tool_input:$i, tool_use_id:$u}
     + (if $a == "" then {} else {agent_id:$a, agent_type:$at} end)'
}
# fire <payload> [marker]: the hook with the run marker (default the fixture's run folder; "-" none); sets out, rc
fire() {
  if [ "${2:-}" = - ]; then
    out=$(printf '%s' "$1" | env -u ORDO_PROJECTRUN python3 "$HOOK" 2>"$work/err"); rc=$?
  else
    out=$(printf '%s' "$1" | ORDO_PROJECTRUN="${2-$RF}" TMPDIR="$work/tmp" python3 "$HOOK" 2>"$work/err"); rc=$?
  fi
}
denied() { [ "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out" 2>/dev/null)" = deny ]; }
reason() { jq -r '.hookSpecificOutput.permissionDecisionReason // empty' <<<"$out" 2>/dev/null; }
# line <n>: line n of the audit file; nlines: its line count
line() { sed -n "${1}p" "$AF"; }
nlines() { wc -l <"$AF" | tr -d ' '; }
sha() { printf '%s' "$1" | shasum -a 256 | cut -c1-64; }
# chained: every line's prev is the SHA-256 of the line before it (independent of the hook's code)
chained() {
  local k=2 prev cur
  [ -s "$AF" ] || return 1
  while [ "$k" -le "$(nlines)" ]; do
    prev=$(line $((k - 1))); cur=$(line "$k")
    [ "$(jq -r .prev <<<"$cur")" = "$(sha "$prev")" ] || return 1
    k=$((k + 1))
  done
}
mode_of() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }
genesis() { (cd "$P" && python3 -I "$SC" genesis "$P" "$RF" >"$work/gout" 2>&1); grc=$?; gout=$(cat "$work/gout"); }

# ---------------------------------------------------------------- outside a run: nothing at all
project
tree() { find "$HOME" "$P" -exec stat -c '%n %Y %s' {} + 2>/dev/null || find "$HOME" "$P" -exec stat -f '%N %m %z' {} +; }
before=$(tree)
for ev in PreToolUse PostToolUse SubagentStart SubagentStop ProjectRunGenesis; do
  fire "$(pl "$ev" Bash '{"command":"git push origin main"}')" -
  [ "$rc" = 0 ] && [ -z "$out" ] && [ ! -s "$work/err" ] && ok "outside a run, $ev: exit 0, no output" || bad "outside a run, $ev: rc=$rc out=[$out] err=[$(cat "$work/err")]"
done
fire "not json" -
[ "$rc" = 0 ] && [ -z "$out" ] && ok "outside a run, a bad payload: exit 0, no output" || bad "outside a run, bad payload: rc=$rc out=[$out]"
fire "$(pl PreToolUse Bash '{"command":"ls"}')" ""
[ "$rc" = 0 ] && [ -z "$out" ] && ok "an empty marker counts as outside a run" || bad "empty marker: rc=$rc out=[$out]"
[ "$before" = "$(tree)" ] && [ ! -e "$HOME/.claude/ordo" ] && ok "outside a run the hook creates, changes and deletes no file" || bad "outside a run a file changed: $(diff <(echo "$before") <(tree) | head -3 | tr '\n' ' ')"

# ---------------------------------------------------------------- genesis through the start check (AC42)
genesis
[ "$grc" = 0 ] && ok "genesis: exit 0" || bad "genesis: rc=$grc [$gout]"
[ -f "$AF" ] && [ "$(nlines)" = 1 ] && ok "genesis: the audit file holds one line" || bad "genesis: no single-line audit file at $AF"
[ "$(mode_of "$AF")" = 600 ] && [ "$(mode_of "$(dirname "$AF")")" = 700 ] && ok "genesis: file mode 600, folder mode 700" || bad "genesis: modes $(mode_of "$AF") $(mode_of "$(dirname "$AF")")"
g=$(line 1)
[ "$(jq -c '[.type,.run,.prev]' <<<"$g")" = "$(jq -nc --arg r "$RF" '["genesis",$r,""]')" ] && ok "genesis line: type genesis, the run folder, empty prev" || bad "genesis line: $g"
grep -qxF "genesis $(sha "$g") $(basename "$AF")" "$RF/audit-chain.txt" 2>/dev/null && ok "genesis: its hash and the file name are recorded in the run folder" || bad "genesis record: $(cat "$RF/audit-chain.txt" 2>&1)"
grep -qF "$AF" <<<"$gout" && ok "genesis: prints the audit file path" || bad "genesis output lacks the path: $gout"
[ "$(python3 -I "$AU" path "$RF")" = "$AF" ] && ok "audit.py path names the file the hook wrote" || bad "audit.py path: $(python3 -I "$AU" path "$RF" 2>&1)"

# ---------------------------------------------------------------- call lines (AC40)
fire "$(pl PreToolUse Read '{"file_path":"/x/a.py"}' toolu_r1)"
[ "$rc" = 0 ] && [ -z "$out" ] && ok "a call in a run: exit 0, not denied" || bad "call: rc=$rc out=[$out] err=[$(cat "$work/err")]"
c=$(line 2)
[ "$(jq -c '[.type,.session_id,.agent_id,.agent_type,.tool,.input,.tool_use_id,.cwd]' <<<"$c")" = "$(jq -nc --arg p "$P" '["call","sess-1","","","Read","/x/a.py","toolu_r1",$p]')" ] \
  && ok "run-session call line: session, empty agent ID and type, tool, path, tool_use_id, cwd" || bad "call line: $c"
[ "$(jq -r .prev <<<"$c")" = "$(sha "$g")" ] && ok "call line: prev is the SHA-256 of the genesis line" || bad "call prev: $c"
jq -e '.time | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")' <<<"$c" >/dev/null && ok "call line: UTC time" || bad "call time: $c"
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest -q"}' toolu_b1 agent-a1 ordo:dev "$P/.claude/worktrees/x")"
c=$(line 3)
[ "$(jq -c '[.agent_id,.agent_type,.tool,.input]' <<<"$c")" = '["agent-a1","ordo:dev","Bash","python3 -m unittest -q"]' ] && ok "helper call line: agent ID and type, the command" || bad "helper call: $c"
chained && ok "the chain holds over every line" || bad "chain broken"

# ---------------------------------------------------------------- outcome lines (AC41)
# last_outcome <tool_use_id>: [outcome, guard, rule] of the last outcome line for that call
last_outcome() { jq -sc --arg u "$1" '[.[] | select(.type == "outcome" and .tool_use_id == $u)] | last | [.outcome, .guard, .rule]' "$AF"; }
fire "$(pl PostToolUse Read '{"file_path":"/x/a.py"}' toolu_r1)"
[ "$(last_outcome toolu_r1)" = '["allowed","",""]' ] && ok "PostToolUse: an outcome line allowed for that tool_use_id" || bad "allowed: $(last_outcome toolu_r1)"
# PostToolUseFailure (an allowed command that exits non-zero, a red test run): outcome failed, the error cut to 200
long=$(printf 'Exit code 1\nAPI_TOKEN=Rt5yU8iO9pLk2jH3 %0300d' 0)
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest"}' toolu_f1)"
fire "$(jq -c --arg e "$long" '. + {error:$e, is_interrupt:false}' <<<"$(pl PostToolUseFailure Bash '{"command":"python3 -m unittest"}' toolu_f1)")"
[ "$(last_outcome toolu_f1)" = '["failed","",""]' ] && ok "PostToolUseFailure: an outcome line failed for that tool_use_id" || bad "failed: $(last_outcome toolu_f1)"
fe=$(jq -sr '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_f1")] | last | .error' "$AF")
[ "$fe" = "$(printf 'Exit code 1\nAPI_TOKEN=Rt5yU8iO9pLk2jH3')" ] && ok "failed line: the error text, cut at 200 characters back to the last whole word" || bad "failed error (${#fe}): $fe"
[ -z "$out" ] && [ "$rc" = 0 ] && ok "PostToolUseFailure: exit 0, prints nothing" || bad "PostToolUseFailure output: rc=$rc [$out]"
# a secret the 200-character cut would split: the split token is dropped, so no fragment is left for the view
straddle=$(printf 'x%.0s' $(seq 1 186))API_TOKEN=Rt5yU8iO9pLk2jH3
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest"}' toolu_f2)"
fire "$(jq -c --arg e "$straddle" '. + {error:$e}' <<<"$(pl PostToolUseFailure Bash '{"command":"python3 -m unittest"}' toolu_f2)")"
fe2=$(jq -sr '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_f2")] | last | .error' "$AF")
! grep -q 'API_TOKEN\|Rt5y' <<<"$fe2" && ok "failed line: a token split by the cut is dropped whole" || bad "straddle error: $fe2"
spaced="Exit code 1: $(printf 'y%.0s' $(seq 1 170)) API_TOKEN=Rt5yU8iO9pLk2jH3"
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest"}' toolu_f3)"
fire "$(jq -c --arg e "$spaced" '. + {error:$e}' <<<"$(pl PostToolUseFailure Bash '{"command":"python3 -m unittest"}' toolu_f3)")"
fe3=$(jq -sr '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_f3")] | last | .error' "$AF")
[ "$fe3" = "Exit code 1: $(printf 'y%.0s' $(seq 1 170))" ] && ok "failed line: the words before a split token stay (near miss: not all dropped)" || bad "spaced error: [$fe3]"
fire "$(pl PreToolUse Bash '{"command":"git push origin main"}' toolu_p1)"
denied && case $(reason) in *"rule run-push"*) true ;; *) false ;; esac && ok "a run-mode guard denial: the audit hook denies too, with the guard's reason" || bad "guard denial: out=[$out]"
[ "$(last_outcome toolu_p1)" = '["denied","guard_bash","run-push"]' ] && ok "a guard denial: an outcome line denied, naming the guard and the rule, at once" || bad "denied: $(last_outcome toolu_p1)"
[ "$(jq -r .type <<<"$(line $(($(nlines) - 1)))")" = call ] && ok "the denied line follows its call line" || bad "denied order"
# an Edit, Write or NotebookEdit of a protected path (AC48): denied by the guard, so a denied line and a block
for t in Edit Write NotebookEdit; do
  k=file_path; [ $t = NotebookEdit ] && k=notebook_path
  fire "$(pl PreToolUse $t "$(jq -nc --arg k $k --arg p "$P/sub/.git/config" '{($k):$p}')" "toolu_e$t")"
  denied && case $(reason) in *"rule run-protected:"*) true ;; *) false ;; esac && [ "$(last_outcome "toolu_e$t")" = '["denied","guard_bash","run-protected"]' ] \
    && ok "$t of a protected path: denied, outcome denied by guard_bash, rule run-protected" || bad "$t protected: $(last_outcome "toolu_e$t") [$out]"
done
# the workflow gate in a run (spec AC18, no run exemption): before ordo:workflow is loaded the run session's Edit and
# Write are denied, with a denied line naming guard workflow_gate and rule workflow-gate; a helper's call is not
loaded() { python3 -I -c 'import sys;sys.dont_write_bytecode=True;sys.path.insert(0,sys.argv[1]);import workflow_gate as w;sys.exit(0 if w.write_record(sys.argv[2]) else 1)' "$plugin/hooks" sess-1; }
pe=$(pl PreToolUse Edit "$(jq -nc --arg p "$P/src/app.py" '{file_path:$p}')" toolu_wg1)
fire "$pe"
denied && case $(reason) in *"ordo:workflow"*"Skill tool"*) true ;; *) false ;; esac && [ "$(last_outcome toolu_wg1)" = '["denied","workflow_gate","workflow-gate"]' ] \
  && ok "workflow gate in a run: the run session's Edit before the load is denied, outcome denied by workflow_gate, rule workflow-gate" || bad "gate Edit: $(last_outcome toolu_wg1) [$out]"
g=$(printf '%s' "$pe" | ORDO_PROJECTRUN="$RF" python3 "$plugin/hooks/workflow_gate.py" gate 2>/dev/null)
[ -n "$g" ] && [ "$g" = "$out" ] && ok "workflow gate and audit hook: the same deny for that Edit" || bad "gate [$g] audit [$out]"
fire "$(pl PreToolUse Write "$(jq -nc --arg p "$P/src/new.py" '{file_path:$p,content:"x"}')" toolu_wg2)"
denied && [ "$(last_outcome toolu_wg2)" = '["denied","workflow_gate","workflow-gate"]' ] && ok "workflow gate in a run: a Write before the load, denied line" || bad "gate Write: $(last_outcome toolu_wg2) [$out]"
# a guard denial comes first: a `git commit` the run mode denies keeps the guard's rule (one denied line)
fire "$(pl PreToolUse Bash '{"command":"git commit -m x"}' toolu_wg5)"
[ "$(jq -sc '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_wg5") | [.guard, .rule]]' "$AF")" = '[["guard_bash","run-path"]]' ] && ok "workflow gate in a run: a call the guard denies gets only the guard's denied line" || bad "guard first: $(jq -sc '[.[] | select(.tool_use_id == "toolu_wg5")]' "$AF")"
fire "$(pl PreToolUse Edit "$(jq -nc --arg p "$P/src/app.py" '{file_path:$p}')" toolu_wg3 agent-a9 ordo:dev)"
[ -z "$out" ] && [ "$(last_outcome toolu_wg3)" = '[null,null,null]' ] && ok "workflow gate in a run: a helper's Edit passes, no outcome yet (near miss)" || bad "gate helper: [$out] $(last_outcome toolu_wg3)"
loaded && ok "fixture: the run session has loaded ordo:workflow" || bad "fixture: no record written"
fire "$(pl PreToolUse Edit "$(jq -nc --arg p "$P/src/app.py" '{file_path:$p}')" toolu_eok)"
[ -z "$out" ] && [ "$(last_outcome toolu_eok)" = '[null,null,null]' ] && ok "an Edit of a normal file: not denied, no outcome yet (near miss)" || bad "Edit normal: [$out] $(last_outcome toolu_eok)"
for f in "$P/CLAUDE.md" "$P/src/app.py"; do
  pe=$(pl PreToolUse Edit "$(jq -nc --arg p "$f" '{file_path:$p}')" toolu_g)
  g=$(printf '%s' "$pe" | ORDO_PROJECTRUN="$RF" python3 "$plugin/hooks/guard_bash.py" 2>/dev/null)
  fire "$pe"; [ "$g" = "$out" ] && ok "guard and audit hook: the same answer for an Edit of ${f#"$P"/}" || bad "Edit ${f#"$P"/}: guard [$g] audit [$out]"
done
# the guard and the audit hook give one decision: the same commands through both, deny or not and the rule
corpus=('git status' 'git push origin main' 'git rebase main' 'git tag v1' 'git commit --amend -m x' 'rm -rf ~' 'ls -la' \
  'git log --output=x' 'caffeinate git push' 'echo "unclosed' 'git switch other' 'python3 -m pytest --basetemp=/x' \
  "python3 -I $skill/audit.py verify $RF" "python3 -I $skill/audit.py path $RF" 'git log > .git/config' 'cat README.md')
same=0; k=0
for c in "${corpus[@]}"; do
  k=$((k + 1)); p=$(pl PreToolUse Bash "$(jq -nc --arg c "$c" '{command:$c}')" "toolu_c$k")
  g=$(printf '%s' "$p" | ORDO_PROJECTRUN="$RF" TMPDIR="$work/tmp" python3 "$plugin/hooks/guard_bash.py" 2>/dev/null | jq -r '.hookSpecificOutput.permissionDecisionReason // "allow"' | sed -n 's/.*rule \([a-z-]*\).*/\1/p; s/^allow$/allow/p'); g=${g:-allow}
  fire "$p"; a=$(last_outcome "toolu_c$k" | jq -r 'if .[0] == "denied" then .[2] else "allow" end')
  { [ "$g" = "$a" ] && { [ "$a" = allow ] && [ -z "$out" ] || denied; }; } && same=$((same + 1)) || bad "guard and audit differ on [$c]: guard $g, audit $a"
done
[ "$same" = "${#corpus[@]}" ] && ok "guard and audit hook: the same decision and rule on all $same commands" || bad "decisions differ on $(( ${#corpus[@]} - same )) commands"
# an error in the guard's run mode: run-error in both (a copy of the hooks folder whose guard_run.py raises)
mkdir -p "$work/brk"; cp "$plugin/hooks/"{audit_hook,guard_bash,guard_run}.py "$work/brk/"
printf '\ndef run_check(*a, **k):\n    raise RuntimeError("injected")\n' >> "$work/brk/guard_run.py"
out=$(printf '%s' "$(pl PreToolUse Bash '{"command":"git status"}' toolu_e1)" | ORDO_PROJECTRUN="$RF" python3 "$work/brk/audit_hook.py" 2>/dev/null)
denied && [ "$(last_outcome toolu_e1)" = '["denied","guard_bash","run-error"]' ] && ok "a guard error: denied as run-error in the audit too" || bad "run-error: $(last_outcome toolu_e1) out=[$out]"
# that copy has no workflow_gate.py: the gate's part fails open, as the gate does (a session with no record, an Edit)
out=$(printf '%s' "$(jq -c '.session_id = "sess-nogate"' <<<"$(pl PreToolUse Edit "$(jq -nc --arg p "$P/src/app.py" '{file_path:$p}')" toolu_e2)")" | ORDO_PROJECTRUN="$RF" python3 "$work/brk/audit_hook.py" 2>/dev/null)
[ -z "$out" ] && [ "$(last_outcome toolu_e2)" = '[null,null,null]' ] && [ "$(jq -r .tool_use_id <<<"$(line "$(nlines)")")" = toolu_e2 ] && ok "workflow_gate.py cannot be imported: the call line is written, no deny" || bad "gate import failure: [$out] $(last_outcome toolu_e2)"

# the review-brief check in a run (item 40, AC12): a reviewer dispatch with no valid Dev-flagged items list is denied with
# the check's own reason, one denied line, guard workflow_gate, rule review-brief; near misses pass with no outcome yet
rv() { jq -nc --arg s "$1" --arg p "$2" '{subagent_type:$s, description:"review", prompt:$p}'; }
nout() { jq -sc --arg u "$1" '[.[] | select(.type == "outcome" and .tool_use_id == $u)] | length' "$AF"; }
nolist=$(rv ordo:code-reviewer "Review the diff. Check AC1.")
fire "$(pl PreToolUse Agent "$nolist" toolu_rv1)"
want=$(printf '%s' "$(pl PreToolUse Agent "$nolist" toolu_rv1)" | python3 "$plugin/hooks/workflow_gate.py" review 2>/dev/null)
denied && [ "$(reason)" = "$(jq -r .hookSpecificOutput.permissionDecisionReason <<<"$want")" ] && [ "$out" = "$want" ] && [ "$(last_outcome toolu_rv1)" = '["denied","workflow_gate","review-brief"]' ] && [ "$(nout toolu_rv1)" = 1 ] \
  && ok "review brief in a run: a reviewer dispatch with no list is denied with the check's own deny, one denied line, guard workflow_gate, rule review-brief" || bad "review deny: [$out] want [$want] $(last_outcome toolu_rv1) n=$(nout toolu_rv1)"
fire "$(pl PreToolUse Agent "$(rv ordo:code-reviewer $'Review.\n\nDev-flagged items:\n- race in open_store: fixed')" toolu_rv2)"
[ -z "$out" ] && [ "$(last_outcome toolu_rv2)" = '[null,null,null]' ] && ok "review brief in a run: a valid list passes, no denied line" || bad "review valid: [$out] $(last_outcome toolu_rv2)"
fire "$(pl PreToolUse Agent "$nolist" toolu_rv3 agent-a9 ordo:dev)"
[ -z "$out" ] && [ "$(last_outcome toolu_rv3)" = '[null,null,null]' ] && ok "review brief in a run: a helper's dispatch passes (near miss)" || bad "review helper: [$out] $(last_outcome toolu_rv3)"
fire "$(pl PreToolUse Agent "$(rv ordo:qa 'Review the diff.')" toolu_rv4)"
[ -z "$out" ] && [ "$(last_outcome toolu_rv4)" = '[null,null,null]' ] && ok "review brief in a run: another agent type passes (near miss)" || bad "review other type: [$out] $(last_outcome toolu_rv4)"
printf 'ordo workflow_gate: off\n' > "$P/CLAUDE.md"
fire "$(pl PreToolUse Agent "$nolist" toolu_rv5)"
[ -z "$out" ] && [ "$(last_outcome toolu_rv5)" = '[null,null,null]' ] && ok "review brief in a run: with ordo workflow_gate: off it passes, no denied line" || bad "review switch off: [$out] $(last_outcome toolu_rv5)"
rm -f "$P/CLAUDE.md"
# another rule denies first: one denied line, with that rule (a copy whose gate_decision denies every call)
mkdir -p "$work/both"; cp "$plugin/hooks/"{audit_hook,guard_bash,guard_run,workflow_gate}.py "$work/both/"
printf '\ndef gate_decision(data):\n    return "gate says no"\n' >> "$work/both/workflow_gate.py"
out=$(printf '%s' "$(pl PreToolUse Agent "$nolist" toolu_rv6)" | ORDO_PROJECTRUN="$RF" python3 "$work/both/audit_hook.py" 2>/dev/null)
denied && [ "$(reason)" = "gate says no" ] && [ "$(last_outcome toolu_rv6)" = '["denied","workflow_gate","workflow-gate"]' ] && [ "$(nout toolu_rv6)" = 1 ] \
  && ok "review brief in a run: a call another rule already denies gets one denied line, with that rule" || bad "review other rule first: [$out] $(last_outcome toolu_rv6) n=$(nout toolu_rv6)"
# a review_decision that raises, or no workflow_gate.py at all: the call passes
mkdir -p "$work/raise"; cp "$plugin/hooks/"{audit_hook,guard_bash,guard_run,workflow_gate}.py "$work/raise/"
printf '\ndef review_decision(data):\n    raise RuntimeError("injected")\n' >> "$work/raise/workflow_gate.py"
out=$(printf '%s' "$(pl PreToolUse Agent "$nolist" toolu_rv7)" | ORDO_PROJECTRUN="$RF" python3 "$work/raise/audit_hook.py" 2>/dev/null)
[ -z "$out" ] && [ "$(last_outcome toolu_rv7)" = '[null,null,null]' ] && [ "$(jq -r .tool_use_id <<<"$(line "$(nlines)")")" = toolu_rv7 ] && ok "review brief in a run: a review_decision that raises passes, the call line is written" || bad "review raises: [$out] $(last_outcome toolu_rv7)"
out=$(printf '%s' "$(pl PreToolUse Agent "$nolist" toolu_rv8)" | ORDO_PROJECTRUN="$RF" python3 "$work/brk/audit_hook.py" 2>/dev/null)
[ -z "$out" ] && [ "$(last_outcome toolu_rv8)" = '[null,null,null]' ] && ok "review brief in a run: no workflow_gate.py passes, the call line is written" || bad "review no module: [$out] $(last_outcome toolu_rv8)"
# outside a run nothing is written
before=$(cat "$AF")
fire "$(pl PreToolUse Agent "$nolist" toolu_rv9)" -
[ -z "$out" ] && [ "$before" = "$(cat "$AF")" ] && ok "review brief outside a run: no output, nothing written" || bad "review outside a run: [$out]"

# ---------------------------------------------------------------- agent lines, not completed (AC40, AC41)
fire "$(pl SubagentStart "" '{}' "" agent-a2 ordo:qa)"
[ "$(jq -c '[.type,.event,.agent_id,.agent_type,.transcript]' <<<"$(line "$(nlines)")")" = '["agent","start","agent-a2","ordo:qa",""]' ] && ok "SubagentStart: an agent start line" || bad "agent start: $(line "$(nlines)")"
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest"}' toolu_q1 agent-a2 ordo:qa)"
fire "$(pl PreToolUse Write '{"file_path":"/x/b.py","content":"SECRET_BODY"}' toolu_q2 agent-a2 ordo:qa)"
fire "$(pl PostToolUse Bash '{"command":"python3 -m unittest"}' toolu_q1 agent-a2 ordo:qa)"
fire "$(pl PreToolUse Read '{"file_path":"/x/c.py"}' toolu_o1 agent-a3 ordo:dev)"   # another helper, still running
fire "$(pl PreToolUse Read '{"file_path":"/x/d.py"}' toolu_m1)"                     # the run session, no PostToolUse yet
! grep -q SECRET_BODY "$AF" && ok "a Write's content is not written, only its path" || bad "Write content in the audit file"
fire "$(jq -c '. + {agent_transcript_path:"/x/sess-1/subagents/agent-agent-a2.jsonl"}' <<<"$(pl SubagentStop "" '{}' "" agent-a2 ordo:qa)")"
[ "$(jq -c '[.event,.agent_id,.transcript]' <<<"$(line "$(nlines)")")" = '["stop","agent-a2","/x/sess-1/subagents/agent-agent-a2.jsonl"]' ] && ok "SubagentStop: an agent stop line with the helper's transcript path" || bad "agent stop: $(line "$(nlines)")"
[ "$(last_outcome toolu_q2)" = '["not completed","","no allow rule or cut off"]' ] && ok "a helper's call with no PostToolUse: not completed when the helper stops" || bad "not completed at stop: $(last_outcome toolu_q2)"
[ "$(jq -sc '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_q1")] | length' "$AF")" = 1 ] && ok "a completed call gets no second outcome at the stop" || bad "q1 outcomes"
[ "$(last_outcome toolu_o1)" = '[null,null,null]' ] && [ "$(last_outcome toolu_m1)" = '[null,null,null]' ] && ok "calls of another running helper and of the run session are not counted early" || bad "early: o1 $(last_outcome toolu_o1) m1 $(last_outcome toolu_m1)"
# a call of the run session counts as not completed only when the run session reconciles (audit.py blocks, alone)
fire "$(pl PreToolUse Bash "$(jq -nc --arg c "cd $P && python3 -I $skill/audit.py blocks $RF" '{command:$c}')" toolu_bx)"
[ "$(last_outcome toolu_m1)" = '[null,null,null]' ] && ok "a blocks call behind another command reconciles nothing" || bad "blocks behind cd: $(last_outcome toolu_m1)"
fire "$(pl PreToolUse Bash "$(jq -nc --arg c "python3 -I $skill/audit.py blocks $RF" '{command:$c}')" toolu_b9 agent-a3 ordo:dev)"
[ "$(last_outcome toolu_m1)" = '[null,null,null]' ] && ok "a helper's blocks call reconciles nothing" || bad "helper blocks: $(last_outcome toolu_m1)"
fire "$(pl PreToolUse Bash "$(jq -nc --arg c "python3 -I $skill/audit.py blocks $RF" '{command:$c}')" toolu_bk)"
[ "$(last_outcome toolu_m1)" = '["not completed","","no allow rule or cut off"]' ] && [ "$(last_outcome toolu_bx)" = '["not completed","","no allow rule or cut off"]' ] && ok "the run session's blocks call: its earlier calls with no outcome become not completed" || bad "blocks reconcile: m1 $(last_outcome toolu_m1)"
[ "$(last_outcome toolu_o1)" = '[null,null,null]' ] && [ "$(last_outcome toolu_bk)" = '[null,null,null]' ] && ok "the blocks call leaves a running helper's calls and itself open" || bad "blocks too wide: o1 $(last_outcome toolu_o1) bk $(last_outcome toolu_bk)"
[ "$(jq -r .tool_use_id <<<"$(line "$(nlines)")")" = toolu_bk ] && ok "the reconcile lines come before the blocks call's own line" || bad "blocks order"
chained && ok "the chain holds after every event" || bad "chain broken after slice 2"

# ---------------------------------------------------------------- append lock under concurrency
before=$(nlines)
for k in $(seq 1 24); do
  printf '%s' "$(pl PreToolUse Read "{\"file_path\":\"/x/par$k\"}" "toolu_par$k" "agent-p$((k % 4))" ordo:dev)" | ORDO_PROJECTRUN="$RF" python3 "$HOOK" >"$work/par$k.out" 2>&1 &
done
wait
[ "$(nlines)" = $((before + 24)) ] && [ -z "$(cat "$work"/par*.out)" ] && ok "24 hook runs at once: 24 lines, none denied" || bad "concurrency: $(( $(nlines) - before )) lines [$(cat "$work"/par*.out | head -2)]"
chained && ok "24 hook runs at once: the chain holds" || bad "concurrency broke the chain"
python3 -I "$AU" verify "$RF" >"$work/v" && grep -q "^ok: $(nlines) lines" "$work/v" && ok "audit.py verify: ok, every line" || bad "verify after concurrency: $(cat "$work/v")"

# ---------------------------------------------------------------- fail closed (AC44)
cp "$AF" "$work/af.good"
# deny_case <label>: the next PreToolUse is denied with an `ordo audit:` reason, PostToolUse prints nothing
deny_case() {
  fire "$(pl PreToolUse Read '{"file_path":"/x/z"}' toolu_z)"
  denied && case $(reason) in "ordo audit:"*) true ;; *) false ;; esac && ok "$1: the call is denied (ordo audit:)" || bad "$1: not denied [$out] [$(cat "$work/err")]"
  fire "$(pl PostToolUse Read '{"file_path":"/x/z"}' toolu_z)"
  [ "$rc" = 0 ] && [ -z "$out" ] && ok "$1: PostToolUse prints nothing, exit 0" || bad "$1: PostToolUse rc=$rc out=[$out]"
  fire "$(pl PreToolUse PushNotification '{"message":"ordo run x stopped: audit log failed."}' toolu_n)"
  [ "$rc" = 0 ] && [ -z "$out" ] && ok "$1: a PushNotification still passes" || bad "$1: PushNotification denied [$out]"
  fire "$(pl PreToolUse ToolSearch '{"query":"select:PushNotification"}' toolu_ts)"
  [ "$rc" = 0 ] && [ -z "$out" ] && ok "$1: a ToolSearch still passes (to load PushNotification)" || bad "$1: ToolSearch denied [$out]"
  fire "$(pl PreToolUse Read '{"file_path":"/x/z"}' toolu_z2)"
  denied && ok "$1: a near miss, Read, is still denied" || bad "$1: Read passed [$out]"
}
restore() { rm -f "$AF"; cp "$work/af.good" "$AF"; chmod 600 "$AF"; }
rm "$AF"; deny_case "audit file deleted"
[ ! -e "$AF" ] && ok "audit file deleted: the hook does not create it again" || bad "the hook re-created the audit file"
restore; chmod 400 "$AF"; deny_case "audit file not writable"; restore
printf '{"type":"call","prev":"%s"}\n' "$(printf '%064d' 0)" >> "$AF"; deny_case "last line does not chain"; restore
printf '{"type":"call",' >> "$AF"; deny_case "last line cut off"; restore
python3 -c 'import sys; p=sys.argv[1]; L=open(p).read().split("\n"); L[-3]=L[-3].replace("\"cwd\"","\"cwX\""); open(p,"w").write("\n".join(L))' "$AF"; deny_case "the line before the last edited"; restore
: > "$AF"; deny_case "audit file emptied"; restore
mv "$AF" "$work/af.moved"; ln -s "$work/af.moved" "$AF"; deny_case "audit file a symlink"; rm "$AF"; restore
grep -q '"toolu_z"' "$work/af.moved" && bad "a line was written through the symlink" || ok "no line written through a symlinked audit file"
d=$(dirname "$AF"); mv "$d" "$d.real"; ln -s "$d.real" "$d"; deny_case "audit folder a symlink"; rm "$d"; mv "$d.real" "$d"
fire "$(pl PreToolUse Read '{"file_path":"/x/z"}' toolu_z)" "$P/docs/projectruns/not-a-run"; denied && ok "a marker that is no run folder: denied" || bad "bad marker: [$out]"
fire "not json"; denied && ok "a payload that is not JSON: denied" || bad "bad payload: [$out]"
fire "$(pl PreToolUse Read '{"file_path":"/x/ok"}' toolu_ok)"; [ -z "$out" ] && chained && ok "restored: calls are written again and the chain holds" || bad "after restore: [$out]"

# ---------------------------------------------------------------- verify: tamper detection (AC43)
au() { python3 -I "$AU" "$@" >"$work/aout" 2>&1; arc=$?; aout=$(cat "$work/aout"); }
cp "$AF" "$work/af.good"
# rechain <from>: rewrite every prev from line <from> on, as a careful forger would (independent of the hook's code)
rechain() { python3 -I - "$AF" "$1" <<'PY'
import hashlib, json, sys
p, k = sys.argv[1], int(sys.argv[2])
L = open(p, "rb").read()[:-1].split(b"\n")
for i in range(max(k, 2) - 1, len(L)):
    o = json.loads(L[i]); o["prev"] = hashlib.sha256(L[i - 1]).hexdigest() if i else ""
    L[i] = json.dumps(o, separators=(",", ":")).encode()
open(p, "wb").write(b"\n".join(L) + b"\n")
PY
}
au verify "$RF"; [ "$arc" = 0 ] && ok "verify: an intact chain passes" || bad "verify intact: $aout"
python3 -c 'import sys; p=sys.argv[1]; L=open(p).read().split("\n"); L[1]=L[1].replace("/x/a.py","/x/A.py"); open(p,"w").write("\n".join(L))' "$AF"
au verify "$RF"; [ "$arc" = 1 ] && [ "$aout" = "broken: line 3: does not chain to the line before it" ] && ok "verify: an edited middle line breaks the chain at the next line" || bad "verify tamper: rc=$arc [$aout]"
rechain 3; au verify "$RF"; [ "$arc" = 0 ] && ok "verify: a consistent rewrite after the genesis passes the chain alone (spec edge case)" || bad "rechain: $aout"
restore
python3 -c 'import sys; p=sys.argv[1]; L=open(p).read().split("\n"); L[0]=L[0].replace("2026-12-20-shop\"","2026-12-20-shop\",\"x\":1"); open(p,"w").write("\n".join(L))' "$AF"; rechain 2
au verify "$RF"; [ "$arc" = 1 ] && [ "$aout" = "broken: line 1: not the genesis line recorded in audit-chain.txt" ] && ok "verify: a whole new chain from another genesis fails on the recorded genesis hash" || bad "new genesis: rc=$arc [$aout]"
restore; mv "$RF/audit-chain.txt" "$work/chain"
au verify "$RF"; [ "$arc" = 1 ] && case $aout in "broken: audit-chain.txt cannot be read"*) true ;; *) false ;; esac && ok "verify: no genesis record, broken" || bad "no record: rc=$arc [$aout]"
mv "$work/chain" "$RF/audit-chain.txt"; rm "$AF"
au verify "$RF"; [ "$arc" = 1 ] && case $aout in "broken: the audit file"*"cannot be opened"*) true ;; *) false ;; esac && ok "verify: a missing audit file, broken" || bad "missing: rc=$arc [$aout]"
restore

# ---------------------------------------------------------------- copy, fingerprint, checkpoint (AC45, Assumption 18)
mv "$RF/.gitignore" "$work/gi"; printf '/transcripts/\n!/transcripts/audit/\n' > "$RF/.gitignore"
au copy "$RF" product-search; [ "$arc" = 2 ] && [ ! -e "$RF/transcripts/audit" ] && ok "copy: refused when the run folder does not ignore transcripts/ (nothing copied)" || bad "copy not ignored: rc=$arc [$aout]"
mv "$work/gi" "$RF/.gitignore"
(cd "$P" && git init -q . && mkdir -p "$RF/transcripts/audit" && touch "$RF/transcripts/audit/x.jsonl" && git check-ignore -q "$RF/transcripts/audit/x.jsonl" && rm "$RF/transcripts/audit/x.jsonl") && ok "the run folder's /transcripts/ line makes git ignore transcripts/audit/" || bad "transcripts/audit not ignored by git"
au copy "$RF" product-search; cpy=$RF/transcripts/audit/$(basename "$AF")
[ "$arc" = 0 ] && cmp -s "$cpy" "$AF" && ok "copy: the audit file copied byte for byte into transcripts/audit/" || bad "copy: rc=$arc [$aout]"
grep -qxF "$(shasum -a 256 "$cpy" | cut -c1-64)  transcripts/audit/$(basename "$AF")" "$RF/fingerprints.sha256" && ok "copy: its SHA-256 in fingerprints.sha256" || bad "copy fingerprint: $(cat "$RF/fingerprints.sha256")"
python3 -I "$skill/transcript_archive.py" verify "$RF" >/dev/null && ok "copy: the fingerprint file still checks with transcript_archive.py verify" || bad "fingerprints do not verify"
grep -qxF "copy product-search transcripts/audit/$(basename "$AF") lines $(nlines) last $(sha "$(line "$(nlines)")")" "$RF/audit-chain.txt" && ok "copy: the line count and last chain hash recorded in audit-chain.txt" || bad "copy record: $(cat "$RF/audit-chain.txt")"
[ "$(mode_of "$cpy")" = 600 ] && ok "copy: mode 600" || bad "copy mode $(mode_of "$cpy")"
fire "$(pl PreToolUse Bash '{"command":"export API_TOKEN=Zx9yW8vU7tS6rQ5p; deploy --key=sk-ant-api03-ABCDEFGHIJKLMNOPQRSTUV"}' toolu_s1)"
au copy "$RF" run; [ "$arc" = 0 ] && [ -f "$cpy" ] && [ -f "${cpy%.jsonl}-1.jsonl" ] && ok "copy: a later copy gets a numbered name, the earlier stays" || bad "second copy: rc=$arc [$aout]"
# a consistent rewrite of lines the copies covered is caught by the recorded checkpoints
python3 -c 'import sys; p=sys.argv[1]; L=open(p).read().split("\n"); L[1]=L[1].replace("/x/a.py","/x/A.py"); open(p,"w").write("\n".join(L))' "$AF"; rechain 3
au verify "$RF"; [ "$arc" = 1 ] && case $aout in "broken: line "*": not the line recorded at the copy for product-search") true ;; *) false ;; esac && ok "verify: a consistent rewrite before a recorded copy fails on that copy's checkpoint" || bad "checkpoint: rc=$arc [$aout]"
cp "$AF" "$work/af.forged"; restore
cp "$work/af.forged" "$AF"; au copy "$RF" card-checkout; [ "$arc" = 1 ] && case $aout in *"broken: line"*) true ;; *) false ;; esac && ok "copy of a broken chain: copied as evidence, exit 1, chain named broken" || bad "copy broken: rc=$arc [$aout]"
! grep -q '^copy card-checkout' "$RF/audit-chain.txt" && ok "copy of a broken chain records no checkpoint" || bad "a broken copy was recorded as a checkpoint"
restore

# ---------------------------------------------------------------- redacted view (AC45, AC20)
au view "$RF"; V=$RF/audit-view.txt
[ "$arc" = 0 ] && [ -f "$V" ] && ok "view: audit-view.txt written" || bad "view: rc=$arc [$aout]"
grep -q 'Rt5yU8iO9pLk2jH3' "$V" && bad "view: the secret in a failed line's error is still in the view" || ok "view: a failed line's error is redacted"
grep -q 'Rt5y' "$V" && bad "view: a fragment of a secret the cut split is in the view" || ok "view: no fragment of a secret split by the cut"
grep -q 'sk-ant-api03\|Zx9yW8vU7tS6rQ5p' "$V" && bad "view: a secret is still in the view" || ok "view: the planted secrets are gone"
[ "$(grep -c '<REDACTED>' "$V")" -ge 1 ] && head -3 "$V" | grep -qi 'redacted' && head -3 "$V" | grep -qi 'not verifiable' && ok "view: matches replaced, marked redacted and not verifiable" || bad "view marking: $(head -3 "$V")"
[ "$(grep -vc '^#' "$V")" = "$(wc -l <"${cpy%.jsonl}-1.jsonl" | tr -d ' ')" ] && ok "view: one line per line of the latest copy" || bad "view line count"
python3 -I "$skill/secret_scan.py" scan "$V" >/dev/null && ok "view: passes the commit scan" || bad "view: the secret scan still finds a match"
grep -q 'sk-ant-api03' "${cpy%.jsonl}-1.jsonl" && ok "view: the unredacted copy keeps the line (git-ignored)" || bad "copy lost the line"

# ---------------------------------------------------------------- blocks: reconcile per item (AC46, AC47, Assumption 19)
project; genesis
W=$P/.claude/worktrees
fire "$(pl PreToolUse Bash '{"command":"git push origin main"}' toolu_k1 agent-s1 ordo:dev "$W/agent-s1")"     # denied, item by --agent
fire "$(pl PreToolUse Bash '{"command":"git tag v1"}' toolu_k2 agent-s2 ordo:qa "$W/agent-s2")"                  # a second helper of the item
fire "$(pl PreToolUse Edit '{"file_path":"/x/outside/notes.md"}' toolu_k3 agent-c1 ordo:dev)"                  # no outcome
fire "$(pl PreToolUse Read '{"file_path":"/x/ok.py"}' toolu_k4 agent-c1 ordo:dev)"
fire "$(pl PostToolUse Read '{"file_path":"/x/ok.py"}' toolu_k4 agent-c1 ordo:dev)"                                # allowed: no block
fire "$(pl SubagentStop "" '{}' "" agent-c1 ordo:dev)"                                                            # k3: not completed
fire "$(pl PreToolUse WebFetch '{"url":"https://x.example/?token=Qw3rTy9uIoP1aSdF"}' toolu_k5 agent-u9 ordo:qa)"   # no item
fire "$(pl SubagentStop "" '{}' "" agent-u9 ordo:qa)"
fire "$(pl PreToolUse Bash '{"command":"curl -H \"Authorization: Bearer abc123def456ghi789\" https://x"}' toolu_k6 "" "" "$W/$NAME-card-checkout")"  # the run session: a folder named like an item says nothing
fire "$(pl PreToolUse Read '{"file_path":"/x/p.py"}' toolu_k9 agent-c2 ordo:qa "$W/$NAME-product-search")"          # --agent alone decides
fire "$(pl SubagentStop "" '{}' "" agent-c2 ordo:qa)"
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest"}' toolu_k7 agent-s1 ordo:dev "$W/agent-s1")"           # failed: no block
fire "$(jq -c '. + {error:"Exit code 1"}' <<<"$(pl PostToolUseFailure Bash '{"command":"python3 -m unittest"}' toolu_k7 agent-s1 ordo:dev "$W/agent-s1")")"
fire "$(pl PreToolUse Edit '{"file_path":"/x/app.py"}' toolu_k8)"               # workflow gate: listed, not counted
fire "$(pl PreToolUse Bash "$(jq -nc --arg c "python3 -I $skill/audit.py blocks $RF --limit 2" '{command:$c}')" toolu_kb)"
printf 'quoted\n' | python3 -I "$skill/decision_log.py" append "$RF" --item product-search --task audit --plan-line p --asked a \
  --choice "blocked call: Bash denied (rule run-push), audit line 2, tool_use_id toolu_k1, agent agent-s1 ordo:dev" --excerpt - >/dev/null
# a decoy entry whose ID only starts like toolu_k2: toolu_k2 stays unlogged
printf 'quoted\n' | python3 -I "$skill/decision_log.py" append "$RF" --item run --task audit --plan-line p --asked a \
  --choice "blocked call: Read not completed, tool_use_id toolu_k2x" --excerpt - >/dev/null
agents="--agent agent-s1=product-search --agent agent-s2=product-search --agent agent-c1=card-checkout --agent agent-c2=card-checkout"
# shellcheck disable=SC2086  # the words are the arguments under test
au blocks "$RF" $agents --limit 2
[ "$arc" = 0 ] && ok "blocks: exit 0" || bad "blocks: rc=$arc [$aout]"
[ "$(grep -c '^block:' <<<"$aout")" = 7 ] && ok "blocks: the seven blocked calls (a workflow-gate deny among them), none of the allowed ones nor the open blocks call" || bad "blocks count: $aout"
grep -qx "  choice: blocked call: Edit denied (rule workflow-gate), audit line [0-9]*, tool_use_id toolu_k8, agent run session" <<<"$aout" \
  && grep -B1 'toolu_k8' <<<"$aout" | grep -q '^block: line [0-9]*, item no item, log none' && ok "blocks: a workflow-gate deny of the run session is listed, for no item, so the audit stays traceable" || bad "blocks k8: $aout"
# each block's line number holds the call with the tool_use_id its choice names (checked against the file itself)
while IFS= read -r l; do
  k=$(sed -n 's/^block: line \([0-9]*\),.*/\1/p' <<<"$l"); u=$(grep -A1 -F "$l" <<<"$aout" | sed -n 's/.*tool_use_id \([^ ,]*\).*/\1/p')
  [ "$(line "$k" | jq -r '[.type,.tool_use_id]|join(" ")')" = "call $u" ] || bad "blocks: line $k is not the call $u"
done < <(grep '^block:' <<<"$aout") && ok "blocks: every line number points at its call line"
grep -qx "block: line 2, item product-search, log D-1" <<<"$aout" && ok "blocks: a helper's call counts for the item --agent names; a logged block names its entry" || bad "blocks k1: $aout"
grep -qx "block: line 4, item product-search, log none" <<<"$aout" && ok "blocks: a second helper of the item counts for it too; not logged: log none" || bad "blocks k2: $aout"
grep -qx "  choice: blocked call: Bash denied (rule run-tag), audit line 4, tool_use_id toolu_k2, agent agent-s2 ordo:qa" <<<"$aout" && ok "blocks: the choice line names tool, outcome, rule, audit line, tool_use_id, agent" || bad "choice k2: $aout"
grep -qx "  choice: blocked call: Edit not completed (rule no allow rule or cut off), audit line 6, tool_use_id toolu_k3, agent agent-c1 ordo:dev" <<<"$aout" && grep -q '^block: line 6, item card-checkout,' <<<"$aout" && ok "blocks: a not-completed helper call counts for the item --agent maps it to" || bad "blocks k3: $aout"
grep -q '^block: line 1[0-9], item no item,' <<<"$aout" && ok "blocks: an unmapped helper's call counts for no item" || bad "blocks k5: $aout"
grep -q 'toolu_k7' <<<"$aout" && bad "blocks: a failed call is listed" || ok "blocks: a failed call (red test run) is never a block"
grep -q 'Qw3rTy9uIoP1aSdF\|abc123def456ghi789' <<<"$aout" && bad "blocks: a secret in an input line" || ok "blocks: input lines are redacted"
grep -qx "  input: /x/outside/notes.md" <<<"$aout" && ok "blocks: the input line names the path" || bad "blocks input: $aout"
# the args line is what the run copies into decision_log.py append: ids and names only, never the call's text
grep -qxF '  args: --item product-search --task audit --choice "blocked call: Bash denied (rule run-tag), audit line 4, tool_use_id toolu_k2, agent agent-s2 ordo:qa" --excerpt-audit 4' <<<"$aout" && ok "blocks: the args line is the ready decision_log.py arguments, with the audit line" || bad "blocks args k2: $aout"
grep -q '^  args: --item run --task audit --choice "blocked call: WebFetch denied\|^  args: --item run --task audit --choice "blocked call: WebFetch not completed' <<<"$aout" && ok "blocks: a call tied to no item logs for item run" || bad "blocks args no item: $aout"
[ "$(grep -c '^  args: ' <<<"$aout")" = 7 ] && ok "blocks: one args line per block" || bad "blocks args count: $aout"
grep '^  args: ' <<<"$aout" | grep -q 'git tag v1\|notes.md\|x.example' && bad "blocks: an args line holds the call's text" || ok "blocks: no args line holds the call's text"
for c in "count: product-search 2" "count: card-checkout 2" "count: no item 2" "limit: product-search 2 of 2 blocks, rule run-tag" "limit: card-checkout 2 of 2 blocks, rule no allow rule or cut off"; do
  grep -qxF "$c" <<<"$aout" && ok "blocks: $c" || bad "blocks: no [$c] in [$aout]"
done
grep -q '^limit: no item' <<<"$aout" && bad "blocks: a limit line for no item" || ok "blocks: no item never reaches the limit"
grep -B1 'toolu_k6' <<<"$aout" | grep -q 'item no item,' && ok "blocks: a run-session call in a folder named like an item's worktree counts for no item" || bad "blocks k6: $aout"
grep -B1 'toolu_k9' <<<"$aout" | grep -q 'item card-checkout,' && ok "blocks: --agent decides, not the folder the helper worked in" || bad "blocks k9: $aout"
[ "$(grep '^unnamed agent' <<<"$aout")" = "unnamed agent: agent-u9 ordo:qa 1 (no --agent names it: its blocked calls count for no item)" ] && ok "blocks: a helper no --agent names is said plainly, once; named ones and the run session are not" || bad "unnamed: $aout"
# shellcheck disable=SC2086
au blocks "$RF" $agents --agent agent-u9=card-checkout; ! grep -q '^unnamed agent' <<<"$aout" && grep -qx "count: card-checkout 3" <<<"$aout" && ok "blocks: once named, no unnamed line and the call counts for the item (near miss)" || bad "all named: $aout"
au blocks "$RF" --limit 3; ! grep -q '^limit:' <<<"$aout" && ok "blocks: under the limit, no limit line (near miss)" || bad "limit 3: $aout"
au blocks "$RF"; [ "$(grep '^count:' <<<"$aout")" = "count: no item 6" ] && [ "$(grep -c '^unnamed agent: ' <<<"$aout")" = 5 ] && ok "blocks: without --agent every helper's call counts for no item, and each helper is named as unnamed" || bad "no agent map: $aout"
for a in "--limit 0" "--limit x" "--lim 2" "--agent c1" "--agent c1=Bad" "stray"; do
  # shellcheck disable=SC2086  # the words are the arguments under test
  au blocks "$RF" $a; [ "$arc" = 2 ] || bad "blocks $a: rc=$arc"
done; ok "blocks: bad options are a usage error"
# (count: no item 2 above: the workflow-gate deny is not counted; the no-allow-rule block of card-checkout is)
# only workflow-gate denies: listed, no count line, no limit line, and not `blocks: none`
project; genesis
fire "$(pl PreToolUse Write '{"file_path":"/x/a.py","content":"x"}' toolu_w1)"
fire "$(pl PreToolUse Write '{"file_path":"/x/b.py","content":"x"}' toolu_w2)"
au blocks "$RF" --limit 1
[ "$arc" = 0 ] && [ "$(grep -c '^block:' <<<"$aout")" = 2 ] && ! grep -q '^count:\|^limit:\|^blocks: none' <<<"$aout" \
  && ok "blocks: workflow-gate denies alone are listed but count toward no limit (--limit 1)" || bad "gate-only blocks: rc=$arc [$aout]"
# review-brief denies: listed with their item, counted toward no limit, alone and beside counted blocks
project; genesis
rvp=$(rv ordo:code-reviewer "Review the diff.")
fire "$(pl PreToolUse Agent "$rvp" toolu_r1)"
au blocks "$RF" --limit 1
[ "$arc" = 0 ] && [ "$(grep -c '^block:' <<<"$aout")" = 1 ] && grep -q '^block: line 2, item no item,' <<<"$aout" && grep -q 'Agent denied (rule review-brief)' <<<"$aout" \
  && ! grep -q '^count:\|^limit:\|^blocks: none' <<<"$aout" && ok "blocks: a review-brief deny alone is listed and counts toward no limit (--limit 1)" || bad "review-only blocks: rc=$arc [$aout]"
fire "$(pl PreToolUse Bash '{"command":"git tag v1"}' toolu_r2)"
fire "$(pl PreToolUse Bash '{"command":"git tag v2"}' toolu_r4 agent-r1 ordo:dev)"
fire "$(pl PreToolUse Agent "$rvp" toolu_r3)"
au blocks "$RF" --agent agent-r1=card-checkout --limit 1
[ "$(grep -c '^block:' <<<"$aout")" = 4 ] && grep -qx "count: no item 1" <<<"$aout" && grep -qx "count: card-checkout 1" <<<"$aout" && grep -qx "limit: card-checkout 1 of 1 blocks, rule run-tag" <<<"$aout" \
  && ok "blocks: review-brief denies beside a counted block are listed, the counts stay 1 and the limit rule is the counted one" || bad "review beside counted: [$aout]"
project; genesis; au blocks "$RF"; [ "$arc" = 0 ] && [ "$aout" = "blocks: none" ] && ok "blocks: none on a chain without blocks" || bad "no blocks: [$aout]"
# a run-session call still open when a blocks call reconciles, then allowed: its allowed is its outcome, no block
bk=$(jq -nc --arg c "python3 -I $skill/audit.py blocks $RF" '{command:$c}')
fire "$(pl PreToolUse Read '{"file_path":"/x/a.py"}' toolu_A)"; fire "$(pl PreToolUse Bash "$bk" toolu_bb)"
fire "$(pl PostToolUse Read '{"file_path":"/x/a.py"}' toolu_A)"; fire "$(pl PostToolUse Bash "$bk" toolu_bb)"
[ "$(jq -sc '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_A") | .outcome]' "$AF")" = '["not completed","allowed"]' ] && ok "fixture: toolu_A has not completed, then allowed" || bad "fixture toolu_A: $(cat "$AF")"
au blocks "$RF"; [ "$aout" = "blocks: none" ] && ok "blocks: a later allowed overrides an earlier not completed" || bad "allowed after not completed: [$aout]"
fire "$(pl PreToolUse Bash '{"command":"python3 -m unittest"}' toolu_F)"; fire "$(pl PreToolUse Bash "$bk" toolu_bf)"
fire "$(jq -c '. + {error:"Exit code 1"}' <<<"$(pl PostToolUseFailure Bash '{"command":"python3 -m unittest"}' toolu_F)")"; fire "$(pl PostToolUse Bash "$bk" toolu_bf)"
[ "$(jq -sc '[.[] | select(.type == "outcome" and .tool_use_id == "toolu_F") | .outcome]' "$AF")" = '["not completed","failed"]' ] && ok "fixture: toolu_F has not completed, then failed" || bad "fixture toolu_F"
au blocks "$RF"; [ "$aout" = "blocks: none" ] && ok "blocks: a later failed overrides an earlier not completed" || bad "failed after not completed: [$aout]"
fire "$(pl PreToolUse Read '{"file_path":"/x/b.py"}' toolu_B)"; fire "$(pl PreToolUse Bash "$bk" toolu_bc)"
au blocks "$RF"; grep -q 'tool_use_id toolu_B,' <<<"$aout" && ok "blocks: not completed with no later outcome stays a block (near miss)" || bad "toolu_B: [$aout]"

# ---------------------------------------------------------------- genesis refusals (AC42) and restart
genesis; [ "$grc" = 0 ] && grep -q '^ok: the audit chain of this run is intact' <<<"$gout" && [ "$(wc -l <"$RF/audit-chain.txt" | tr -d ' ')" = 1 ] && ok "genesis on a restart: verifies, writes nothing" || bad "restart genesis: rc=$grc [$gout]"
printf 'x\n' >> "$AF"; genesis; [ "$grc" = 2 ] && grep -q '^refused: audit chain broken' <<<"$gout" && ok "genesis on a restart with a broken chain: refused" || bad "restart broken: rc=$grc [$gout]"
project; mkdir -p "$(dirname "$AF")"; printf '{}\n' > "$AF"; genesis
[ "$grc" = 2 ] && grep -q '^refused: an audit file .* exists' <<<"$gout" && [ ! -e "$RF/audit-chain.txt" ] && ok "genesis: refused over an audit file it did not make" || bad "genesis over a file: rc=$grc [$gout]"
# a plugin copy whose hooks.json lacks the audit hook, or whose hook writes nothing: refused, no record
cpplugin() { rm -rf "$work/pl"; mkdir -p "$work/pl/skills"; cp -R "$plugin/hooks" "$work/pl/"; cp -R "$skill" "$work/pl/skills/"; }
cpplugin; jq '.hooks.SubagentStop |= map(select(.hooks[0].command | contains("audit_hook") | not))' "$plugin/hooks/hooks.json" > "$work/pl/hooks/hooks.json"
project; (cd "$P" && python3 -I "$work/pl/skills/projectrun/start_check.py" genesis "$P" "$RF" >"$work/gout" 2>&1); grc=$?; gout=$(cat "$work/gout")
[ "$grc" = 2 ] && grep -qx 'refused: audit hook not registered: hooks.json has no SubagentStop entry running hooks/audit_hook.py' <<<"$gout" && [ ! -e "$AF" ] && [ ! -e "$RF/audit-chain.txt" ] && ok "genesis: refused when hooks.json does not register the hook (SubagentStop)" || bad "unregistered: rc=$grc [$gout]"
cpplugin; jq '.hooks.PostToolUseFailure |= map(select(.hooks[0].command | contains("audit_hook") | not))' "$plugin/hooks/hooks.json" > "$work/pl/hooks/hooks.json"
project; (cd "$P" && python3 -I "$work/pl/skills/projectrun/start_check.py" genesis "$P" "$RF" >"$work/gout" 2>&1); grc=$?; gout=$(cat "$work/gout")
[ "$grc" = 2 ] && grep -qx 'refused: audit hook not registered: hooks.json has no PostToolUseFailure entry with matcher \* running hooks/audit_hook.py' <<<"$gout" && ok "genesis: refused when hooks.json does not register the hook on PostToolUseFailure" || bad "no PostToolUseFailure: rc=$grc [$gout]"
cpplugin; jq '.hooks.PreToolUse |= map(if (.hooks[0].command | contains("audit_hook")) then .matcher = "Bash" else . end)' "$plugin/hooks/hooks.json" > "$work/pl/hooks/hooks.json"
project; (cd "$P" && python3 -I "$work/pl/skills/projectrun/start_check.py" genesis "$P" "$RF" >"$work/gout" 2>&1); grc=$?; gout=$(cat "$work/gout")
[ "$grc" = 2 ] && grep -q 'no PreToolUse entry with matcher \*' <<<"$gout" && ok "genesis: refused when the PreToolUse entry does not match every tool" || bad "matcher: rc=$grc [$gout]"
cpplugin; printf 'import sys\nsys.exit(0)\n' > "$work/pl/hooks/audit_hook.py"
project; (cd "$P" && python3 -I "$work/pl/skills/projectrun/start_check.py" genesis "$P" "$RF" >"$work/gout" 2>&1); grc=$?; gout=$(cat "$work/gout")
[ "$grc" = 2 ] && grep -qx 'refused: the audit hook did not write the genesis line (FileNotFoundError)' <<<"$gout" && [ ! -e "$RF/audit-chain.txt" ] && ok "genesis: refused when the hook writes no genesis line" || bad "silent hook: rc=$grc [$gout]"
cpplugin; project; (cd "$P" && python3 -I "$work/pl/skills/projectrun/start_check.py" genesis "$P" "$RF" >/dev/null 2>&1) && ok "genesis: the unchanged plugin copy passes (control of the three refusals)" || bad "control copy refused"

# ---------------------------------------------------------------- hooks.json registration (read by Claude Code and start_check.py)
hj=$plugin/hooks/hooks.json
AE='{"type":"command","command":"[ -z \"$ORDO_PROJECTRUN\" ] || python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/audit_hook.py\"","timeout":10}'
for ev in PreToolUse PostToolUse PostToolUseFailure; do
  [ "$(jq -c ".hooks.$ev | last" "$hj")" = '{"matcher":"*","hooks":['"$AE"']}' ] && ok "hooks.json: $ev audit entry, matcher *, last" || bad "hooks.json $ev: $(jq -c ".hooks.$ev | last" "$hj")"
done
for ev in SubagentStart SubagentStop; do
  [ "$(jq -c ".hooks.$ev | last" "$hj")" = '{"hooks":['"$AE"']}' ] && ok "hooks.json: $ev audit entry, no matcher, last" || bad "hooks.json $ev: $(jq -c ".hooks.$ev | last" "$hj")"
done
[ "$(jq '[.hooks[][] | .hooks[] | select(.command | contains("audit_hook.py"))] | length' "$hj")" = 5 ] && ok "hooks.json: the audit hook on exactly those five events" || bad "hooks.json: audit hook count"
python3 -I - "$plugin/hooks/audit_hook.py" <<'PY' && ok "audit_hook.py imports only the standard library, guard_bash and workflow_gate" || bad "audit_hook.py imports a non-stdlib module"
import ast, sys
tree = ast.parse(open(sys.argv[1]).read())
mods = {a.name.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.Import) for a in n.names}
mods |= {n.module.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.ImportFrom) and n.module and n.level == 0}
sys.exit(1 if sorted(m for m in mods if m not in sys.stdlib_module_names and m not in ("guard_bash", "workflow_gate")) else 0)
PY
# the registered command starts no python without the marker (a python3 stub on PATH records each start), and exits 0
cmd=$(jq -r '.hooks.PreToolUse | last | .hooks[0].command' "$hj")
mkdir -p "$work/stub"; printf '#!/bin/sh\necho started >> "%s/stub/starts"\n' "$work" > "$work/stub/python3"; chmod +x "$work/stub/python3"
for m in unset empty; do
  if [ $m = unset ]; then env -u ORDO_PROJECTRUN PATH="$work/stub:$PATH" CLAUDE_PLUGIN_ROOT="$plugin" sh -c "$cmd" </dev/null >"$work/so" 2>&1; r=$?
  else ORDO_PROJECTRUN='' PATH="$work/stub:$PATH" CLAUDE_PLUGIN_ROOT="$plugin" sh -c "$cmd" </dev/null >"$work/so" 2>&1; r=$?; fi
  [ "$r" = 0 ] && [ ! -s "$work/so" ] && [ ! -e "$work/stub/starts" ] && ok "hooks.json command, marker $m: exit 0, silent, no python started" || bad "marker $m: rc=$r [$(cat "$work/so")] starts=$(cat "$work/stub/starts" 2>/dev/null)"
done
ORDO_PROJECTRUN="$RF" PATH="$work/stub:$PATH" CLAUDE_PLUGIN_ROOT="$plugin" sh -c "$cmd" </dev/null >/dev/null 2>&1
[ -e "$work/stub/starts" ] && ok "hooks.json command, marker set: python starts (near miss)" || bad "marker set: no python started"
project; genesis; before=$(nlines)
printf '%s' "$(pl PreToolUse Read '{"file_path":"/x/q"}' toolu_hj)" | ORDO_PROJECTRUN="$RF" CLAUDE_PLUGIN_ROOT="$plugin" sh -c "$cmd" >/dev/null 2>&1
[ "$(nlines)" = $((before + 1)) ] && ok "hooks.json command, marker set: the real hook writes its line" || bad "hooks.json command wrote no line"
# a run writes no .pyc next to the hook or the guard it imports
mkdir -p "$work/nopyc"; cp "$plugin/hooks/"{audit_hook,guard_bash,guard_run}.py "$work/nopyc/"
project; genesis
printf '%s' "$(pl PreToolUse Bash '{"command":"git push"}' toolu_y)" | env -u PYTHONDONTWRITEBYTECODE ORDO_PROJECTRUN="$RF" python3 "$work/nopyc/audit_hook.py" >/dev/null 2>&1
[ "$(find "$work/nopyc" | wc -l | tr -d ' ')" = 4 ] && [ "$(nlines)" = 3 ] && ok "the hook writes no .pyc beside itself (and did write its lines)" || bad "pyc or no lines: $(find "$work/nopyc" | tr '\n' ' ')"

# ---------------------------------------------------------------- session: the run session's ID, from the audit file (AC21, AC51)
# The run cannot `echo "$CLAUDE_CODE_SESSION_ID"` (denied under dontAsk); the hook wrote the ID into each call line.
project; genesis
au session "$RF"
[ "$arc" = 1 ] && grep -q '^broken: ' <<<"$aout" && ok "session: no call line yet is a broken line, exit 1" || bad "session before any call: rc=$arc [$aout]"
fire "$(pl PreToolUse Bash '{"command":"python3 x"}' toolu_s1)"
fire "$(jq -c '.session_id="sess-helper"' <<<"$(pl PreToolUse Read '{"file_path":"/x/a"}' toolu_s2 agent-h1 ordo:dev)")"
au session "$RF"
[ "$arc" = 0 ] && [ "$aout" = sess-1 ] && ok "session: prints the run session's ID, a helper's call line (an agent ID) skipped" || bad "session: rc=$arc [$aout]"
fire "$(jq -c '.session_id="sess-2"' <<<"$(pl PreToolUse Bash '{"command":"python3 y"}' toolu_s3)")"
au session "$RF"
[ "$arc" = 0 ] && [ "$aout" = sess-2 ] && ok "session: after a restart, the latest run session's ID" || bad "session after restart: rc=$arc [$aout]"
fire "$(jq -c '.session_id="a b;c"' <<<"$(pl PreToolUse Bash '{"command":"python3 z"}' toolu_s4)")"
au session "$RF"
[ "$arc" = 1 ] && grep -q '^broken: ' <<<"$aout" && ! grep -q 'a b' <<<"$aout" && ok "session: an ID that is not letters, digits, hyphen and underscore is refused, not printed" || bad "bad session id: rc=$arc [$aout]"
au session; [ "$arc" = 2 ] && ok "session: no run folder is a usage error" || bad "session usage: rc=$arc [$aout]"
rm "$AF"; au session "$RF"; [ "$arc" = 1 ] && grep -q '^broken: ' <<<"$aout" && ok "session: a missing audit file is a broken line, exit 1" || bad "session without file: rc=$arc [$aout]"

# ---------------------------------------------------------------- allow rules: one rule per audit.py subcommand the run uses
P0=$(cd "$work" && mkdir -p r/docs/projectruns/$NAME && cd r && pwd -P)
rules=$(python3 -I "$skill/allow_rules.py" list "$P0" "$P0/docs/projectruns/$NAME")
for s in verify copy view blocks session; do grep -qxF "allow: Bash(python3 -I $skill/audit.py $s:*)" <<<"$rules" && ok "allow rule: audit.py $s" || bad "no allow rule for audit.py $s"; done
grep -q 'audit.py path\|audit.py:\*\|audit.py genesis' <<<"$rules" && bad "an allow rule wider than the five subcommands" || ok "no allow rule for audit.py path or a bare audit.py"

echo
# a stray marker (no run is going, or the audit file is gone): every call is denied, and the reason names the marker and the fix
fire "$(pl PreToolUse Read '{"file_path":"/x/q"}' toolu_stray)" "$work/nowhere/docs/projectruns/2026-01-01-none"
denied && r=$(reason) && case $r in *"ORDO_PROJECTRUN=$work/nowhere/docs/projectruns/2026-01-01-none"*"settings.local.json"*"remove that"*"start a new session"*) true ;; *) false ;; esac &&
  ok "a marker whose audit file is missing: denied, the reason names the marker value and the fix" || bad "stray marker reason [$out]"

echo "test-audit: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
