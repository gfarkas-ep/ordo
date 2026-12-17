// State logic of the ordo badge mod (badge.mjs). Pure: no file, process or network access.
// Plain ES module with the .mjs extension: node loads it without a flag, and a mod
// can load it by its extensionless name.
export const LOADED = '◉ ordo';
export const NOT_LOADED = '○ ordo: not loaded';

// Blue (the logo navy's hue, lightened), the colour of the row's text, loaded or not.
export const LOADED_COLOR = '#7599F0';


// A skill name of ordo: `ordo:` and a name without space or further colon.
const ORDO_SKILL = /^ordo:[^\s:]+$/;

// Next flag from the current flag, a tool.call event and its awaited result.
// Turns on only for the main session's successful load of any ordo skill (ordo:<name>);
// anything else, including malformed input, returns the flag as it was.
export function nextLoaded(flag, event, result) {
  if (
    event !== null && typeof event === 'object' &&
    event.tool === 'Skill' &&
    typeof event.skill === 'string' && ORDO_SKILL.test(event.skill) &&
    event.agentId == null &&
    result !== null && typeof result === 'object' &&
    result.isError !== true &&
    result.deny === undefined
  ) {
    return true;
  }
  return flag;
}

// True when a prompt.submit event is a slash command the person typed for one of ordo's skills.
// The engine sets `command` (its name is `ordo:<skill>`; a bare name could be the user's own
// command) and sets isMeta on a prompt the person did not type. skill.prompt is not used: a
// subagent's preloaded skill (ordo:dev, ordo:qa preload ordo:tdd) raises it too.
export function isOrdoCommand(event) {
  return (
    event !== null && typeof event === 'object' &&
    event.isMeta !== true &&
    event.command !== null && typeof event.command === 'object' &&
    typeof event.command.name === 'string' && ORDO_SKILL.test(event.command.name)
  );
}

export function render(flag) {
  return flag === true ? LOADED : NOT_LOADED;
}

// True when the status line has a row to spare for the badge: maxRows exceeds the rows the
// user's own output takes. One row per line of text, none when it is null or empty (no command,
// or it printed nothing); a trailing newline adds no row. Lines are cut at the edge by the
// engine, never wrapped, so a line is one row. In fullscreen the engine keeps one blank row for
// a command that drew nothing; counting 0 there leaves our row one short of the platform's cut,
// which maxRows then enforces. A maxRows that is not a number leaves no spare row.
export function hasSpareRow(maxRows, text) {
  if (typeof maxRows !== 'number') return false;
  const userRows = typeof text === 'string' && text !== '' ? text.replace(/\n+$/, '').split('\n').length : 0;
  return maxRows - userRows >= 1;
}
