#!/bin/sh
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

# As design-asks-project-type, plus a project CLAUDE.md whose stored goal equals the ROADMAP.md goal exactly.
cat > store.js <<'JS'
// Account storage: rows are { id, name, email }.
const rows = [];
function addAccount(name, email) { rows.push({ id: rows.length + 1, name, email }); return rows.length; }
function findByName(name) { return rows.find((r) => r.name === name); }
module.exports = { rows, addAccount, findByName };
JS
cat > auth.js <<'JS'
// Sign-in: looks an account up by its name.
const { findByName } = require("./store");
function signIn(name) { const a = findByName(name); return a ? { ok: true, id: a.id } : { ok: false }; }
module.exports = { signIn };
JS
cat > api.js <<'JS'
// HTTP-style handlers that return plain objects.
const { addAccount, rows } = require("./store");
function createAccount(body) { return { id: addAccount(body.name, body.email) }; }
function getAccount(id) { const a = rows.find((r) => r.id === id); return a ? { name: a.name, email: a.email } : null; }
module.exports = { createAccount, getAccount };
JS
cat > README.md <<'MD'
# Accounts
A small account service: store.js keeps the rows, auth.js signs users in, api.js exposes handlers.
MD
cat > ROADMAP.md <<'MD'
# Roadmap

## Current goal
Split the user name into first and last name across the store, auth and api modules.
Plan: none yet

## Later
- Password reset by email
MD
cat > CLAUDE.md <<'MD'
# Accounts service

Small account service in plain JavaScript.

ordo project_type: prototype
ordo project_type_goal: Split the user name into first and last name across the store, auth and api modules.
MD
