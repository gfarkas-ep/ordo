#!/usr/bin/env bash
# Tests the badge state logic (plugins/ordo/hooks/badge-state.mjs) outside Claude Code:
# event -> flag in a fake $.state -> rendered string. Event shapes are the ones recorded
# by the T0 probe (docs/plans/2026-12-13-status-line-badge.md, Progress).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOD="$ROOT/plugins/ordo/hooks/badge-state.mjs"

if ! command -v node >/dev/null 2>&1; then
  echo "FAIL: node is not installed; test-badge.sh needs it"
  echo "0 passed, 1 failed"
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/check.mjs" <<'JS'
const { LOADED, NOT_LOADED, LOADED_COLOR, nextLoaded, isOrdoCommand, render, hasSpareRow, onFirstLine } = await import(process.env.BADGE_MOD);

let pass = 0, fail = 0;
const check = (name, ok) => { if (ok) { pass++; console.log('PASS ' + name); } else { fail++; console.log('FAIL ' + name); } };

// Fake $ holding the flag the way $.state would; the glue mirrors what the mod will do.
const fresh = () => ({ state: {} });
const handle = ($, event, result) => { $.state.loaded = nextLoaded($.state.loaded, event, result); };
const shown = ($) => render($.state.loaded);
const ok = { ref: 'r', result: 'Launching skill', text: 't' };
const load = (skill, extra = {}) => ({ tool: 'Skill', skill, tool_use_id: 'toolu_x', ...extra });

// Fixed expected texts (spec A4), not taken from the module.
check('LOADED text is ◉ ordo', LOADED === '◉ ordo');
check('NOT_LOADED text is ○ ordo: not loaded', NOT_LOADED === '○ ordo: not loaded');

{ const $ = fresh(); check('fresh state renders ordo: not loaded', shown($) === '○ ordo: not loaded'); }

{ const $ = fresh(); handle($, load('ordo:workflow'), ok);
  check('main-session ordo:workflow load renders ordo', shown($) === '◉ ordo'); }

{ const $ = fresh(); handle($, load('ordo:workflow', { agentId: null }), ok);
  check('agentId null (as on main-session result events) counts as main session', shown($) === '◉ ordo'); }

{ const $ = fresh(); handle($, load('ordo:workflow', { agentId: 'a3808deaef776492f' }), ok);
  check('subagent load leaves not loaded', shown($) === '○ ordo: not loaded'); }

{ const $ = fresh(); handle($, load('ordo:workflow'), { ...ok, isError: true });
  check('failed load (isError true) leaves not loaded', shown($) === '○ ordo: not loaded'); }

{ const $ = fresh(); handle($, load('ordo:workflow'), { ...ok, isError: false });
  check('result with isError false counts as success', shown($) === '◉ ordo'); }

{ const $ = fresh(); handle($, load('ordo:workflow'), { deny: 'blocked by policy' });
  check('denied load ({ deny } without isError) leaves not loaded', shown($) === '○ ordo: not loaded'); }
{ const $ = fresh(); handle($, load('ordo:workflow'), { deny: '' });
  check('denied load with an empty reason leaves not loaded', shown($) === '○ ordo: not loaded'); }
{ const $ = fresh(); handle($, load('ordo:workflow'), { ...ok, deny: undefined });
  check('result with deny undefined counts as success', shown($) === '◉ ordo'); }

for (const name of ['ordo:workflow', 'ordo:goal', 'ordo:tdd', 'ordo:spike']) {
  const $ = fresh(); handle($, load(name), ok);
  check(`main-session load of ${name} renders ordo`, shown($) === '◉ ordo');
}

for (const name of ['other:workflow', 'other:goal', 'workflow', 'goal', 'ordo', 'ordo:', 'Ordo:goal', 'ordo:goal ', 'xordo:goal', 'ordo:a:b', 'ordo: goal']) {
  const $ = fresh(); handle($, load(name), ok);
  check(`name ${JSON.stringify(name)} leaves not loaded`, shown($) === '○ ordo: not loaded');
}

{ const $ = fresh(); handle($, { tool: 'Skill', tool_use_id: 'x' }, ok);
  check('event without skill leaves not loaded', shown($) === '○ ordo: not loaded'); }
{ const $ = fresh(); handle($, { skill: 'ordo:workflow', tool_use_id: 'x' }, ok);
  check('event without tool leaves not loaded', shown($) === '○ ordo: not loaded'); }
{ const $ = fresh(); handle($, load('ordo:workflow', { tool: 'Read' }), ok);
  check('other tool carrying the skill name leaves not loaded', shown($) === '○ ordo: not loaded'); }
{ const $ = fresh(); handle($, load('ordo:workflow', { tool: 'skill' }), ok);
  check('tool name in other case leaves not loaded', shown($) === '○ ordo: not loaded'); }

for (const [label, ev, res] of [
  ['null event', null, ok], ['undefined event', undefined, ok], ['string event', 'Skill', ok],
  ['null result', load('ordo:workflow'), null], ['undefined result', load('ordo:workflow'), undefined],
  ['string result', load('ordo:workflow'), 'ok'], ['numeric skill', load(5), ok],
]) {
  const $ = fresh();
  let threw = false;
  try { handle($, ev, res); } catch { threw = true; }
  check(`${label} does not throw`, !threw);
  check(`${label} leaves not loaded`, shown($) === '○ ordo: not loaded');
}

{ const $ = fresh(); handle($, load('ordo:workflow'), ok);
  handle($, load('ordo:workflow'), ok);
  check('second load stays ordo', shown($) === '◉ ordo'); }

{ const $ = fresh(); handle($, load('ordo:workflow'), ok);
  handle($, { cwd: '/x', surface: 'cli', isInteractive: true }, undefined);
  handle($, { skill: 'ordo:workflow', source: 'plugin', pluginName: 'ordo' }, ok);
  check('non-tool event (session start, skill prompt) leaves ordo', shown($) === '◉ ordo'); }

{ const $ = fresh(); handle($, load('ordo:workflow'), ok);
  handle($, load('other:workflow'), ok);
  handle($, load('ordo:workflow', { agentId: 'a1' }), { ...ok, isError: true });
  handle($, null, null);
  check('later non-matching events never turn the flag off', shown($) === '◉ ordo'); }

// Typed load (prompt.submit): the engine sets `command` on a slash command the person typed; the
// name is `ordo:<skill>`. A bare name could be the user's own command, and isMeta marks a prompt the
// person did not type.
const cmd = (name, extra = {}) => ({ text: '/x', command: { name, args: '' }, wait: false, ...extra });
for (const [label, ev, want] of [
  ['ordo:goal', cmd('ordo:goal'), true],
  ['ordo:workflow', cmd('ordo:workflow'), true],
  ['ordo:goal with isMeta undefined', cmd('ordo:goal', { isMeta: undefined }), true],
  ['ordo:goal with isMeta true (not typed)', cmd('ordo:goal', { isMeta: true }), false],
  ['bare goal', cmd('goal'), false],
  ['other plugin skill', cmd('other:goal'), false],
  ['empty name after the prefix', cmd('ordo:'), false],
  ['name with a space', cmd('ordo:goal x'), false],
  ['second colon', cmd('ordo:a:b'), false],
  ['upper case plugin', cmd('Ordo:goal'), false],
  ['built-in command', cmd('compact'), false],
  ['no command (plain text)', { text: 'ordo:goal', wait: false }, false],
  ['command without name', { text: '/x', command: {} }, false],
  ['non-string name', cmd(5), false],
  ['null command', { text: '/x', command: null }, false],
  ['null event', null, false], ['undefined event', undefined, false], ['string event', 'ordo:goal', false],
]) {
  let got, threw = false;
  try { got = isOrdoCommand(ev); } catch { threw = true; }
  check(`isOrdoCommand: ${label} is ${want}`, !threw && got === want);
}

// The loaded colour is blue, the logo navy's hue lightened (the drawing is checked by the engine test, which CI skips).
check('emblems are the single code points U+25C9 and U+25CB, then a space', LOADED.codePointAt(0) === 0x25C9 && NOT_LOADED.codePointAt(0) === 0x25CB && LOADED[1] === ' ' && NOT_LOADED[1] === ' ');
check('LOADED_COLOR is the chosen blue #7599F0', LOADED_COLOR === '#7599F0');

for (const flag of [undefined, null, true, false, 0, 1, '', 'ordo', 'yes', {}, []]) {
  const out = render(flag);
  check(`render(${JSON.stringify(flag)}) is exactly one of the two strings`, out === '◉ ordo' || out === '○ ordo: not loaded');
}
check('render(true) is ◉ ordo', render(true) === '◉ ordo');
check('render(false) is ○ ordo: not loaded', render(false) === '○ ordo: not loaded');
check('render of a truthy non-true value (1, "ordo") is ordo: not loaded', render(1) === '○ ordo: not loaded' && render('ordo') === '○ ordo: not loaded');

// Spare row (AC11, spec A-rows): a row is spare when maxRows exceeds the lines the user's own
// status line output takes (none for null or empty text, one per line, trailing newlines ignored).
for (const [label, maxRows, text, want] of [
  ['null text, maxRows 1', 1, null, true],
  ['maxRows 0', 0, null, false],
  ['one line, maxRows 1', 1, 'a', false],
  ['one line with trailing newline, maxRows 2', 2, 'a\n', true],
  ['two lines, maxRows 2', 2, 'a\nb', false],
  ['undefined maxRows', undefined, 'a', false],
  ['empty text, maxRows 1', 1, '', true],
  ['non-number maxRows', '5', null, false],
  ['two lines, maxRows 3', 3, 'a\nb', true],
]) {
  let got, threw = false;
  try { got = hasSpareRow(maxRows, text); } catch { threw = true; }
  check(`hasSpareRow: ${label} is ${want}`, !threw && got === want);
}

// The badge on the user's first line (item 44). ON and OFF are the badge as it must be written: its
// own blue, then the default colour again (the engine draws an explicit colour at full strength and
// SGR 39 returns to its grey). Expected strings are written out; blanks are counted by hand:
// `◉ ordo` has 6 columns, `○ ordo: not loaded` 18.
const E = '\x1b';
const ON = '\x1b[38;2;117;153;240m◉ ordo\x1b[39m';
const OFF = '\x1b[38;2;117;153;240m○ ordo: not loaded\x1b[39m';
for (const [label, text, flag, want] of [
  ['exactly enough blanks (7) for the loaded badge', '       main', true, ON + ' main'],
  ['one blank too few (6)', '      main', true, null],
  ['exactly enough blanks (19) for the not-loaded badge', '                   main', false, OFF + ' main'],
  ['one blank too few (18) for the not-loaded badge', '                  main', false, null],
  ['wide right-aligned line behind a reset', `${E}[0m                              ${E}[32mmain${E}[0m  Opus`, true,
    `${ON}${E}[0m                        ${E}[32mmain${E}[0m  Opus`],
  ['two-line output: the second line is untouched', '          main\n          second\n', true, `${ON}    main\n          second\n`],
  ['room on the second line only', 'main\n          second', true, null],
  ['empty first line', '\n          second', true, null],
  ['SGR code in the middle of the replaced blanks still applies after the badge', `   ${E}[1;31m       main`, true, `${ON}${E}[1;31m    main`],
  ['several SGR codes keep their order', `${E}[2m  ${E}[0m  ${E}[38:5:4m    main`, true, `${ON}${E}[2m${E}[0m${E}[38:5:4m  main`],
  ['SGR code after the replaced blanks stays in place', `      ${E}[33m main`, true, `${ON}${E}[33m main`],
  ['SGR codes do not count as blanks', `   ${E}[1;31m   main`, true, null],
  ['text at the start', 'main          x', true, null],
  ['tab among the blanks', '   \t       main', true, null],
  ['blank-only line with room', '          ', true, `${ON}    `],
  ['blank-only line without room', '      ', true, null],
  ['OSC 8 link before the blanks', `${E}]8;;https://x.y${E}\\          main`, true, null],
  ['OSC 8 link after enough blanks is kept', `          ${E}]8;;https://x.y${E}\\main${E}]8;;${E}\\`, true,
    `${ON}    ${E}]8;;https://x.y${E}\\main${E}]8;;${E}\\`],
  ['malformed escape code before enough blanks', `${E}[31          main`, true, null],
  ['escape code that is not SGR among the blanks', `   ${E}[2K       main`, true, null],
  ['no-break spaces', '\u00a0\u00a0\u00a0\u00a0\u00a0\u00a0\u00a0\u00a0main', true, null],
  ['null', null, true, null], ['undefined', undefined, true, null], ['empty', '', true, null],
  ['number', 5, true, null], ['array of blanks', ['          main'], true, null],
]) {
  let got, threw = false;
  try { got = onFirstLine(5, text, flag); } catch { threw = true; }
  check(`onFirstLine: ${label}`, !threw && got === want);
}

// The engine cuts a rewritten text at maxRows, and does not cut the one passed on unchanged: the
// badge goes on the first line only when every row of the user's fits.
for (const [label, maxRows, text, want] of [
  ['one row, maxRows 1 (no spare row)', 1, '          main', `${ON}    main`],
  ['one row and a trailing newline, maxRows 1', 1, '          main\n', `${ON}    main\n`],
  ['one row, maxRows 0', 0, '          main', null],
  ['three rows, maxRows 3', 3, '          main\nb\nc', `${ON}    main\nb\nc`],
  ['three rows, maxRows 2', 2, '          main\nb\nc', null],
  ['maxRows undefined', undefined, '          main', null],
  ['maxRows not a number', '5', '          main', null],
]) {
  let got, threw = false;
  try { got = onFirstLine(maxRows, text, true); } catch { threw = true; }
  check(`onFirstLine: ${label}`, !threw && got === want);
}

console.log(`SUMMARY ${pass} ${fail}`);
JS

out="$(BADGE_MOD="file://$MOD" node "$TMP/check.mjs" 2>&1)"
node_rc=$?
grep '^FAIL' <<<"$out"
pass="$(grep -c '^PASS' <<<"$out")"
fail="$(grep -c '^FAIL' <<<"$out")"
if [ "$node_rc" -ne 0 ] || ! grep -q '^SUMMARY' <<<"$out"; then
  echo "FAIL: node run did not finish"
  tail -5 <<<"$out"
  fail=$((fail + 1))
fi

# badge-state must reach nothing outside itself: no import, require, re-export (from '...'),
# and no process, globalThis, fetch or getBuiltinModule (no file, process or network access).
# Comment-only lines are ignored.
code="$(grep -vE '^[[:space:]]*//' "$MOD")"
if grep -qE "(^|[^A-Za-z_.])(import|require)[[:space:]]*[({\"'\`A-Za-z*]|from[[:space:]]*['\"\`]|(^|[^A-Za-z0-9_$])(process|globalThis|fetch|getBuiltinModule)([^A-Za-z0-9_$]|$)" <<<"$code"; then
  echo "FAIL: badge-state.mjs reaches outside itself (import, require, from, process, globalThis, fetch, getBuiltinModule)"
  fail=$((fail + 1))
else
  pass=$((pass + 1))
fi

# hooks.json (AC1): parses, holds a "modules" array naming the badge file next to "hooks", and the file exists.
HJ="$ROOT/plugins/ordo/hooks/hooks.json"
mod_rel="$(node -e '
const fs = require("fs");
let j; try { j = JSON.parse(fs.readFileSync(process.argv[1], "utf8")); } catch { console.log("PARSE"); process.exit(0); }
const m = j.modules;
if (!Array.isArray(m)) console.log("NOARRAY");
else if (typeof j.hooks !== "object" || j.hooks === null) console.log("NOHOOKS");
else console.log(m.filter((x) => typeof x === "string" && /(^|\/)badge\.mjs$/.test(x)).join("\n") || "NOBADGE");
' "$HJ" 2>&1)"
case "$mod_rel" in
  PARSE|NOARRAY|NOHOOKS|NOBADGE|"")
    echo "FAIL: hooks.json is not valid JSON holding a modules array that names badge.mjs beside hooks ($mod_rel)"
    fail=$((fail + 1)) ;;
  *)
    pass=$((pass + 1))
    if [ -f "$ROOT/plugins/ordo/hooks/$mod_rel" ]; then pass=$((pass + 1)); else
      echo "FAIL: hooks.json names $mod_rel but plugins/ordo/hooks/$mod_rel does not exist"
      fail=$((fail + 1))
    fi ;;
esac

# badge.mjs may import badge-state and nothing else, and reaches no process, globalThis, fetch or
# getBuiltinModule. The one allowed import line is removed first; comment-only lines are ignored.
BADGE="$ROOT/plugins/ordo/hooks/badge.mjs"
if [ ! -f "$BADGE" ]; then
  echo "FAIL: plugins/ordo/hooks/badge.mjs does not exist"
  fail=$((fail + 1))
else
  bcode="$(grep -vE '^[[:space:]]*//' "$BADGE" | grep -vE "^import \{[^}]*\} from '\./badge-state(\.mjs)?';?[[:space:]]*$")"
  if grep -qE "(^|[^A-Za-z_.])(import|require)[[:space:]]*[({\"'\`A-Za-z*]|from[[:space:]]*['\"\`]|(^|[^A-Za-z0-9_$])(process|globalThis|fetch|getBuiltinModule)([^A-Za-z0-9_$]|$)" <<<"$bcode"; then
    echo "FAIL: badge.mjs imports or reaches more than badge-state (import, require, from, process, globalThis, fetch, getBuiltinModule)"
    fail=$((fail + 1))
  elif bad="$(grep -oE '\$(\.[A-Za-z_]+|\[)' <<<"$bcode" | grep -vxE '\$\.(state|ui)')" && [ -n "$bad" ]; then
    echo "FAIL: badge.mjs uses \$ nouns other than \$.state and \$.ui (e.g. \$.fs, \$.model, \$.http): $(tr '\n' ' ' <<<"$bad")"
    fail=$((fail + 1))
  elif ! grep -qE "^import \{[^}]*\} from '\./badge-state(\.mjs)?';?[[:space:]]*$" "$BADGE"; then
    echo "FAIL: badge.mjs does not import badge-state"
    fail=$((fail + 1))
  else
    pass=$((pass + 1))
  fi
fi

# Registration (AC2, AC10; also checked by the engine test, which CI lacks): badge.mjs hooks ui.render
# on component StatusLine, prompt.submit, and tool.call on the Skill tool, and names no AbovePrompt.
# Comment-only lines are ignored.
if [ -f "$BADGE" ]; then
  rcode="$(grep -vE '^[[:space:]]*//' "$BADGE")"
  for pat in "on\\('ui\\.render', \\{ component: 'StatusLine' \\}" "on\\('prompt\\.submit'" "on\\('tool\\.call', \\{ tool: 'Skill' \\}"; do
    if grep -qE "$pat" <<<"$rcode"; then pass=$((pass + 1)); else
      echo "FAIL: badge.mjs does not register a hook matching: $pat"
      fail=$((fail + 1))
    fi
  done
  if grep -q 'AbovePrompt' <<<"$rcode"; then
    echo "FAIL: badge.mjs names AbovePrompt (the row is under the status line)"
    fail=$((fail + 1))
  else
    pass=$((pass + 1))
  fi
fi

# Engine test (scripts/badge-engine.test.ts): the wiring of badge.mjs to the events, $.state and the
# StatusLine row, run by `claude plugin test` on a temp copy of the plugin. The test file stays out of
# plugins/. Without `claude` on the PATH (CI) it is skipped with a visible line.
if command -v claude >/dev/null 2>&1; then
  ETMP="$(mktemp -d)"
  trap 'rm -rf "$TMP" "$ETMP"' EXIT
  cp -R "$ROOT/plugins/ordo" "$ETMP/ordo"
  cp "$ROOT/scripts/badge-engine.test.ts" "$ETMP/ordo/badge-engine.test.ts"
  eout="$(cd "$ETMP/ordo" && perl -e 'alarm 120; exec @ARGV' claude plugin test < /dev/null 2>&1)"
  erc=$?
  epass="$(sed -n 's/^ *\([0-9][0-9]*\) pass$/\1/p' <<<"$eout" | tail -1)"
  efail="$(sed -n 's/^ *\([0-9][0-9]*\) fail$/\1/p' <<<"$eout" | tail -1)"
  if [ -z "$epass" ] || [ -z "$efail" ]; then
    echo "FAIL: claude plugin test did not print its pass/fail counts (exit $erc)"
    tail -10 <<<"$eout"
    fail=$((fail + 1))
  else
    grep '^(fail)' <<<"$eout"
    pass=$((pass + epass))
    fail=$((fail + efail))
    if [ "$erc" -ne 0 ] && [ "$efail" -eq 0 ]; then
      echo "FAIL: claude plugin test exited $erc with 0 failures counted"
      fail=$((fail + 1))
    fi
  fi
else
  echo "SKIP: claude not on PATH; badge engine test not run"
fi

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
