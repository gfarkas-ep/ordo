// Engine test of the ordo badge mod (plugins/ordo/hooks/badge.mjs): the wiring of events,
// $.state and the StatusLine row. Run by scripts/test-badge.sh, which copies plugins/ordo to
// a temp folder, drops this file in it and runs `claude plugin test` there. It is not shipped
// inside the plugin.
import { expect, test } from 'claude-code/testing'

const LINE = (props: any = {}) => ({
  plugin: 'ordo', component: 'StatusLine', surface: 'terminal',
  props: { text: 'my line', isManaged: false, isWorking: false, maxRows: 5, columns: 80, ...props },
}) as any

// Stands in for the engine's own draw of the user's output (the harness draws an opaque node with
// no text): a hook beneath the badge that draws the text it was handed as `user: <text>`, the
// escape character shown as ␛ (the engine refuses it in a hook's own Text). Call it first in a test,
// before $ is used.
const engineDraw = (on: any) => on('ui.render', { component: 'StatusLine' }, ($: any, e: any) => {
  const { Text } = $.ui.resolve(e)
  return h(Text, null, 'user: ' + (e.props.text ?? '').replaceAll('\x1b', '␛'))
})

// The ordo row's text under a StatusLine with these props, and the text drawn for the user.
async function row($: any, props: any = {}) {
  const ui = await $.ui.mount(LINE(props))
  const t = await ui.find({ type: 'Text', text: /^[◉○] ordo/ })
  const user = await ui.find({ type: 'Text', text: /^user: / })
  await ui.unmount()
  return { row: t?.text, user: user?.text }
}
const shown = async ($: any) => (await row($)).row

const WF = { tool: 'Skill', skill: 'ordo:workflow' } as any
const okResult = { result: { a: 1 }, text: 'hi', context: ['c'] }

test('fresh session renders ordo: not loaded', async ($) => {
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('main-session ordo:workflow load renders ordo, result passes unchanged', async ($, on) => {
  on('tool.call', () => okResult)
  const r = await $.tool.call(WF)
  expect(r as any).toEqual(okResult)
  expect(await shown($)).toBe('◉ ordo')
})

test('subagent load (agentId) does not flip', async ($, on) => {
  on('tool.call', () => okResult)
  await $.tool.call({ ...WF, agentId: 'a1' })
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('failed load (isError) does not flip, result passes', async ($, on) => {
  on('tool.call', () => ({ result: {}, isError: true }))
  const r = await $.tool.call(WF)
  expect((r as any).isError).toBe(true)
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('denied load does not flip, deny passes', async ($, on) => {
  on('tool.call', () => ({ deny: 'blocked by policy' }))
  const r = await $.tool.call(WF)
  expect((r as any).deny).toBe('blocked by policy')
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('main-session load of another ordo skill renders ordo', async ($, on) => {
  on('tool.call', () => okResult)
  await $.tool.call({ tool: 'Skill', skill: 'ordo:goal' } as any)
  expect(await shown($)).toBe('◉ ordo')
})

test("another plugin's skill does not flip", async ($, on) => {
  on('tool.call', () => okResult)
  await $.tool.call({ tool: 'Skill', skill: 'other:goal' } as any)
  expect(await shown($)).toBe('○ ordo: not loaded')
})

// The drawn colour: both rows in blue #7599F0, loaded or not.
const colourOf = async ($: any) => {
  const ui = await $.ui.mount(LINE())
  const t = await ui.find({ type: 'Text', text: /^[◉○] ordo/ })
  await ui.unmount()
  return (t as any)?.props?.color
}

test('loaded text is drawn in blue #7599F0', async ($, on) => {
  on('tool.call', () => okResult)
  await $.tool.call(WF)
  expect(await colourOf($)).toBe('#7599F0')
})

test('not-loaded text is drawn in blue #7599F0', async ($) => {
  expect(await colourOf($)).toBe('#7599F0')
})

test('row sits under the user text, user text unchanged', async ($, on) => {
  engineDraw(on)
  const r = await row($)
  expect(r.row).toBe('○ ordo: not loaded')
  expect(r.user).toBe('user: my line')
})

test('no status line text (null) still shows the row', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: null })
  expect(r.row).toBe('○ ordo: not loaded')
})

test('maxRows with no spare row: no ordo row, user text still drawn', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: 'my line', maxRows: 1 })
  expect(r.row).toBeUndefined()
  expect(r.user).toBe('user: my line')
  const none = await row($, { text: null, maxRows: 0 })
  expect(none.row).toBeUndefined()
})

test('a two-line user text with maxRows 2 leaves no spare row', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: 'my line\nsecond', maxRows: 2 })
  expect(r.row).toBeUndefined()
  expect(r.user).toBe('user: my line\nsecond')
  const spare = await row($, { text: 'my line\nsecond\n', maxRows: 3 })
  expect(spare.row).toBe('○ ordo: not loaded')
})

// The badge on the user's first line: the engine is handed a rewritten text, and no ordo row is added.
test('blanks at the start of the first line: badge drawn there, no own row, later line untouched', async ($, on) => {
  engineDraw(on)
  const text = '\x1b[0m                    \x1b[32mmain\n   second'
  const r = await row($, { text })
  expect(r.user).toBe('user: ␛[38;2;117;153;240m○ ordo: not loaded␛[39m␛[0m  ␛[32mmain\n   second')
  expect(r.row).toBeUndefined()
})

test('the loaded badge is drawn on the first line after a load', async ($, on) => {
  engineDraw(on)
  on('tool.call', () => okResult)
  await $.tool.call(WF)
  const r = await row($, { text: '          main' })
  expect(r.user).toBe('user: ␛[38;2;117;153;240m◉ ordo␛[39m    main')
  expect(r.row).toBeUndefined()
})

test('first line needs no spare row: drawn with maxRows equal to the user rows', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: '                    main\nsecond', maxRows: 2 })
  expect(r.user).toBe('user: ␛[38;2;117;153;240m○ ordo: not loaded␛[39m  main\nsecond')
})

test('maxRows below the user rows: the text passes unchanged (a rewritten text would be cut)', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: '                    main\nsecond', maxRows: 1 })
  expect(r.user).toBe('user:                     main\nsecond')
  expect(r.row).toBeUndefined()
})

test('too few blanks: own row under the unchanged user text', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: '                  main' })
  expect(r.user).toBe('user:                   main')
  expect(r.row).toBe('○ ordo: not loaded')
})

test('no AbovePrompt row any more', async ($) => {
  const ui = await $.ui.mount({
    plugin: 'ordo', component: 'AbovePrompt', surface: 'terminal',
    props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 10, columns: 80 },
  } as any)
  expect(await ui.find({ type: 'Text', text: /ordo/ })).toBeUndefined()
  await ui.unmount()
})

// A slash command the person typed: the engine sets `command` on prompt.submit. A preload into a
// subagent raises only skill.prompt, so it must not count (it is how ordo:dev and ordo:qa load ordo:tdd).
const SUBMIT = (name: string, extra: any = {}) => ({ text: '/x', command: { name, args: '' }, ...extra }) as any
const PRELOAD = { skill: 'tdd', pluginName: 'ordo', text: 't', frontmatter: {}, source: 'plugin' } as any

test('typed /ordo:goal (prompt.submit) flips to ordo, result unchanged', async ($, on) => {
  on('prompt.submit', (_$: any, e: any) => ({ text: e.text }))
  const r = await $.prompt.submit(SUBMIT('ordo:goal'))
  expect((r as any).text).toBe('/x')
  expect(await shown($)).toBe('◉ ordo')
})

test('typed /ordo:workflow flips', async ($, on) => {
  on('prompt.submit', (_$: any, e: any) => ({ text: e.text }))
  await $.prompt.submit(SUBMIT('ordo:workflow'))
  expect(await shown($)).toBe('◉ ordo')
})

test('typed command of another plugin, a bare name or a plain prompt does not flip', async ($, on) => {
  on('prompt.submit', (_$: any, e: any) => ({ text: e.text }))
  await $.prompt.submit(SUBMIT('other:goal'))
  await $.prompt.submit(SUBMIT('goal'))
  await $.prompt.submit({ text: 'ordo:goal' } as any)
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('typed /ordo:goal dropped by another hook does not flip', async ($, on) => {
  on('prompt.submit', () => ({ drop: 'no' }))
  await $.prompt.submit(SUBMIT('ordo:goal'))
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('a skill.prompt of an ordo skill alone (subagent preload) does not flip', async ($, on) => {
  on('skill.prompt', () => ({ text: 'body' }))
  await $.skill.prompt(PRELOAD)
  await $.skill.prompt({ ...PRELOAD, skill: 'ordo:tdd' })
  expect(await shown($)).toBe('○ ordo: not loaded')
})

test('skill.prompt inside a Skill tool.call of a subagent does not flip', async ($, on) => {
  on('tool.call', async () => { await $.skill.prompt(PRELOAD); return okResult })
  on('skill.prompt', () => ({ text: 'body' }))
  await $.tool.call({ ...WF, agentId: 'a1' })
  expect(await shown($)).toBe('○ ordo: not loaded')
})

// The tests below check only that the session result passes when state throws. They cannot
// see whether the badge's own try/catch did the work: the engine skips a hook that throws after
// `next` and keeps what stands, so the result is the same with the catch removed, and a passing
// test has no hook-failure record to read (a failure report lists skipped hooks, a pass does not;
// hooks the test registers sit beneath the plugin and never see its failures). The catches are
// kept for the badge's own contract (AC9); no test here proves them.
test('prompt.submit result passes when state.set throws', async ($, on) => {
  on('prompt.submit', (_$: any, e: any) => ({ text: e.text }))
  on('state.set', () => { throw new Error('boom') })
  const r = await $.prompt.submit(SUBMIT('ordo:goal'))
  expect((r as any).text).toBe('/x')
})

test('tool result passes when state.set throws', async ($, on) => {
  on('tool.call', () => okResult)
  on('state.set', () => { throw new Error('boom') })
  const r = await $.tool.call(WF)
  expect((r as any).text).toBe('hi')
})

test('tool result passes when state.get throws', async ($, on) => {
  on('tool.call', () => okResult)
  on('state.get', () => { throw new Error('boom') })
  const r = await $.tool.call(WF)
  expect((r as any).text).toBe('hi')
})
