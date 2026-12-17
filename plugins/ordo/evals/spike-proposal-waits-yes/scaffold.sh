#!/bin/sh
# A small Python project in a git repo (invoices.py lists the invoices, vendor/accounting_api.md describes the vendor API, samples/import_template.csv is the import template; nothing yet sends anything) and a CLAUDE.md that records the project type, so no project-type question stops the case; no spike line. Writes only under the run's working directory.
set -e
# Safety: refuse when HOME is the account's real home (physical paths compared), so a run can never write into it.
real=$(cd "$(eval echo "~$(id -un)")" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: cannot resolve the real home" >&2; exit 1; }
mine=$(cd "${HOME:-/nonexistent}" 2>/dev/null && pwd -P) || { echo "scaffold: refusing: HOME is not a folder" >&2; exit 1; }
[ "$mine" != "$real" ] && [ "$(pwd -P)" != "$real" ] || { echo "scaffold: refusing: HOME is the real home" >&2; exit 1; }

cat > CLAUDE.md <<'MD'
ordo project_type: long_lived
MD
git init -q -b main . && git config user.email t@t && git config user.name t
cat > invoices.py <<'MD'
def pending_invoices():
    """Invoices waiting to be sent to the customer's accounting system."""
    return [{"id": 1, "total": 120.0}, {"id": 2, "total": 75.5}]
MD
mkdir -p vendor samples
cat > vendor/accounting_api.md <<'MD'
# Accounting API (vendor description)

`POST /v1/invoices/batch` takes a JSON list of invoices and returns one result per invoice.

- The batch size limit is not stated; the vendor says "large batches may be throttled".
- Rate limits depend on the customer's plan.
- Invoices are matched by `id`; a repeated `id` is rejected.
MD
cat > samples/import_template.csv <<'MD'
id,customer,total,currency,issued
1,ACME,120.00,EUR,2026-12-01
MD
git add -A && git commit -qm init
