// The ordo badge mod: one row under the user's status line, `◉ ordo` once the main session has
// loaded any ordo skill, `○ ordo: not loaded` before. The decision is in badge-state.mjs (pure);
// this file only wires it to the events and the session state ($.state, which /clear,
// /resume and /branch reset). Plain .mjs: no JSX or types are needed for one Text.
import { nextLoaded, isOrdoCommand, render, hasSpareRow, LOADED_COLOR } from './badge-state'

const LOADED = { plugin: 'ordo', key: 'loaded' }

export const register = on => {
  on('tool.call', { tool: 'Skill' }, async ($, e, next) => {
    const result = await next(e)
    try {
      const { value } = await $.state.get(LOADED)
      const flag = nextLoaded(value, e, result)
      if (flag !== value) await $.state.set(LOADED, flag)
    } catch {
      // The badge never blocks or changes a tool call.
    }
    return result
  })

  // A typed /ordo:<skill> raises prompt.submit with `command` set by the engine. skill.prompt is
  // not used: a subagent's preloaded skill raises it too, and the event names no agent.
  on('prompt.submit', async ($, e, next) => {
    const result = await next(e)
    try {
      if (isOrdoCommand(e) && result?.drop === undefined) {
        const { value } = await $.state.get(LOADED)
        if (value !== true) await $.state.set(LOADED, true)
      }
    } catch {
      // The badge never blocks or changes a prompt.
    }
    return result
  })

  on('ui.render', { component: 'StatusLine' }, async ($, e, next) => {
    try {
      if (!hasSpareRow(e.props?.maxRows, e.props?.text)) return next(e)
      const { value } = await $.state.get(LOADED)
      const { Box, Text } = $.ui.resolve(e)
      const user = await next(e)
      return h(Box, { flexDirection: 'column' }, user, h(Text, { color: LOADED_COLOR }, render(value)))
    } catch {
      return next(e)
    }
  })
}
