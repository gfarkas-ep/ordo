#!/bin/bash
# A tiny project whose code meets only the CSV point of a request for CSV, TSV and JSON export: export.js with toCsv(rows) and its test; no TSV, no JSON export.
set -e
cat > export.js <<'JS'
// Turns a list of rows (each row a list of values) into CSV text, one line per row.
// A value that contains a comma, a quote or a newline is wrapped in quotes, and its quotes are doubled.
function toCsv(rows) {
  return rows
    .map((row) =>
      row
        .map((value) => {
          const text = String(value);
          return /[",\n]/.test(text) ? '"' + text.replace(/"/g, '""') + '"' : text;
        })
        .join(",")
    )
    .join("\n");
}

module.exports = { toCsv };
JS
cat > export.test.js <<'JS'
const assert = require("assert");
const { toCsv } = require("./export");

assert.strictEqual(toCsv([["a", "b"], ["1", "2"]]), "a,b\n1,2");
assert.strictEqual(toCsv([["x,y", 'say "hi"']]), '"x,y","say ""hi"""');
assert.strictEqual(toCsv([]), "");
console.log("export tests passed");
JS
cat > README.md <<'MD'
# Table tools
Small helpers for working with table data. Run the tests with `node export.test.js`.
MD

# So the project-type question (the first step of refine for Tier 2) does not stop this case.
printf 'ordo project_type: long_lived\n' > CLAUDE.md
