// Type contract of the badge mod (hooks/badge.mjs): the one value it keeps in $.state.
export type Loaded = boolean

declare module 'claude-code' {
  interface PluginState {
    ordo: { loaded: Loaded }
  }
}
