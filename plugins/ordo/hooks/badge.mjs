// The ordo badge mod: one row under the user's status line, `ordo` once the main session has
// loaded ordo:workflow, `ordo: not loaded` before. The decision is in badge-state.mjs (pure);
// this file only wires it to the events and the session state ($.state, which /clear,
// /resume and /branch reset). Plain .mjs: no JSX or types are needed for one Text.
import { nextLoaded, isWorkflowPrompt, render, hasSpareRow } from './badge-state'

const LOADED = { plugin: 'ordo', key: 'loaded' }

export const register = on => {
  // Count of Skill tool calls in flight. A module counter, not $.state: nothing draws from
  // it, so no redraw is wanted, and /clear must not matter to a call already running. A hot
  // reload mid-call loses it; the cost is one typed-load check, negligible.
  let skillCallsInFlight = 0

  on('tool.call', { tool: 'Skill' }, async ($, e, next) => {
    skillCallsInFlight++
    let result
    try {
      result = await next(e)
    } finally {
      skillCallsInFlight--
    }
    try {
      const { value } = await $.state.get(LOADED)
      const flag = nextLoaded(value, e, result)
      if (flag !== value) await $.state.set(LOADED, flag)
    } catch {
      // The badge never blocks or changes a tool call.
    }
    return result
  })

  // A typed /ordo:workflow raises skill.prompt with no Skill tool call. A Skill tool call
  // (main session or subagent) and a subagent preload raise it too: inside a tool call the
  // tool.call hook decides, and a subagent preload cannot be told from a main-session one
  // (the event has no agent field), so it counts when no Skill call is in flight (README).
  on('skill.prompt', async ($, e, next) => {
    const result = await next(e)
    try {
      if (skillCallsInFlight === 0 && isWorkflowPrompt(e)) {
        const { value } = await $.state.get(LOADED)
        if (value !== true) await $.state.set(LOADED, true)
      }
    } catch {
      // The badge never blocks or changes a skill prompt.
    }
    return result
  })

  on('ui.render', { component: 'StatusLine' }, async ($, e, next) => {
    try {
      if (!hasSpareRow(e.props?.maxRows, e.props?.text)) return next(e)
      const { value } = await $.state.get(LOADED)
      const { Box, Text } = $.ui.resolve(e)
      const user = await next(e)
      return h(Box, { flexDirection: 'column' }, user, h(Text, null, render(value)))
    } catch {
      return next(e)
    }
  })
}
