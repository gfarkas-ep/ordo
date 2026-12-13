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
// no text): a hook beneath the badge that draws the text it was handed as `user: <text>`. Call it
// first in a test, before $ is used.
const engineDraw = (on: any) => on('ui.render', { component: 'StatusLine' }, ($: any, e: any) => {
  const { Text } = $.ui.resolve(e)
  return h(Text, null, 'user: ' + (e.props.text ?? ''))
})

// The ordo row's text under a StatusLine with these props, and the text drawn for the user.
async function row($: any, props: any = {}) {
  const ui = await $.ui.mount(LINE(props))
  const t = await ui.find({ type: 'Text', text: /^ordo/ })
  const user = await ui.find({ type: 'Text', text: /^user: / })
  await ui.unmount()
  return { row: t?.text, user: user?.text }
}
const shown = async ($: any) => (await row($)).row

const WF = { tool: 'Skill', skill: 'ordo:workflow' } as any
const okResult = { result: { a: 1 }, text: 'hi', context: ['c'] }

test('fresh session renders ordo: not loaded', async ($) => {
  expect(await shown($)).toBe('ordo: not loaded')
})

test('main-session ordo:workflow load renders ordo, result passes unchanged', async ($, on) => {
  on('tool.call', () => okResult)
  const r = await $.tool.call(WF)
  expect(r as any).toEqual(okResult)
  expect(await shown($)).toBe('ordo')
})

test('subagent load (agentId) does not flip', async ($, on) => {
  on('tool.call', () => okResult)
  await $.tool.call({ ...WF, agentId: 'a1' })
  expect(await shown($)).toBe('ordo: not loaded')
})

test('failed load (isError) does not flip, result passes', async ($, on) => {
  on('tool.call', () => ({ result: {}, isError: true }))
  const r = await $.tool.call(WF)
  expect((r as any).isError).toBe(true)
  expect(await shown($)).toBe('ordo: not loaded')
})

test('denied load does not flip, deny passes', async ($, on) => {
  on('tool.call', () => ({ deny: 'blocked by policy' }))
  const r = await $.tool.call(WF)
  expect((r as any).deny).toBe('blocked by policy')
  expect(await shown($)).toBe('ordo: not loaded')
})

test('other skill does not flip', async ($, on) => {
  on('tool.call', () => okResult)
  await $.tool.call({ tool: 'Skill', skill: 'ordo:goal' } as any)
  expect(await shown($)).toBe('ordo: not loaded')
})

test('row sits under the user text, user text unchanged', async ($, on) => {
  engineDraw(on)
  const r = await row($)
  expect(r.row).toBe('ordo: not loaded')
  expect(r.user).toBe('user: my line')
})

test('no status line text (null) still shows the row', async ($, on) => {
  engineDraw(on)
  const r = await row($, { text: null })
  expect(r.row).toBe('ordo: not loaded')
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
  expect(spare.row).toBe('ordo: not loaded')
})

test('no AbovePrompt row any more', async ($) => {
  const ui = await $.ui.mount({
    plugin: 'ordo', component: 'AbovePrompt', surface: 'terminal',
    props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 10, columns: 80 },
  } as any)
  expect(await ui.find({ type: 'Text', text: /ordo/ })).toBeUndefined()
  await ui.unmount()
})

const TYPED = { skill: 'workflow', pluginName: 'ordo', text: 't', frontmatter: {}, source: 'plugin' } as any

test('typed /ordo:workflow (skill.prompt, no Skill call) flips to ordo, result unchanged', async ($, on) => {
  on('skill.prompt', () => ({ text: 'body' }))
  const r = await $.skill.prompt(TYPED)
  expect((r as any).text).toBe('body')
  expect(await shown($)).toBe('ordo')
})

test('typed load with the full name ordo:workflow flips', async ($, on) => {
  on('skill.prompt', () => ({ text: 'body' }))
  await $.skill.prompt({ ...TYPED, skill: 'ordo:workflow' })
  expect(await shown($)).toBe('ordo')
})

test("other plugin's workflow via skill.prompt does not flip", async ($, on) => {
  on('skill.prompt', () => ({ text: 'body' }))
  await $.skill.prompt({ ...TYPED, pluginName: 'other' })
  await $.skill.prompt({ ...TYPED, pluginName: undefined })
  expect(await shown($)).toBe('ordo: not loaded')
})

test('skill.prompt inside a subagent Skill tool.call does not flip', async ($, on) => {
  on('tool.call', async () => { await $.skill.prompt(TYPED); return okResult })
  on('skill.prompt', () => ({ text: 'body' }))
  await $.tool.call({ ...WF, agentId: 'a1' })
  expect(await shown($)).toBe('ordo: not loaded')
})

test('skill.prompt inside a failed Skill tool.call does not flip', async ($, on) => {
  on('tool.call', async () => { await $.skill.prompt(TYPED); return { result: {}, isError: true } })
  on('skill.prompt', () => ({ text: 'body' }))
  await $.tool.call(WF)
  expect(await shown($)).toBe('ordo: not loaded')
})

test('typed load after a Skill tool.call finished still counts (in-flight mark cleared)', async ($, on) => {
  on('tool.call', () => ({ result: {}, isError: true }))
  on('skill.prompt', () => ({ text: 'body' }))
  await $.tool.call(WF)
  await $.skill.prompt(TYPED)
  expect(await shown($)).toBe('ordo')
})

test('in-flight mark is cleared when the Skill tool.call throws', async ($, on) => {
  on('tool.call', () => { throw new Error('boom') })
  on('skill.prompt', () => ({ text: 'body' }))
  await $.tool.call(WF).catch(() => {})
  await $.skill.prompt(TYPED)
  expect(await shown($)).toBe('ordo')
})

// The three tests below check only that the session result passes when state throws. They cannot
// see whether the badge's own try/catch did the work: the engine skips a hook that throws after
// `next` and keeps what stands, so the result is the same with the catch removed, and a passing
// test has no hook-failure record to read (a failure report lists skipped hooks, a pass does not;
// hooks the test registers sit beneath the plugin and never see its failures). The catches are
// kept for the badge's own contract (AC9); no test here proves them.
test('skill.prompt result passes when state.set throws', async ($, on) => {
  on('skill.prompt', () => ({ text: 'body' }))
  on('state.set', () => { throw new Error('boom') })
  const r = await $.skill.prompt(TYPED)
  expect((r as any).text).toBe('body')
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
