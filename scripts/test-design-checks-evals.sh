#!/bin/bash
# Free tests for the design-checks eval cases (design document, part 20b, T1a): no agent runs, no paid eval.
# Checks: case files and tag, scaffolds in a throwaway HOME, hint-free prompts, grants for the max-0 graders,
# # catches: comments, grader regexes on matching and non-matching samples (run with node), and the eight-part
# wording of design-draft-approval.
set -uo pipefail

. "$(dirname "${BASH_SOURCE[0]}")/eval-helpers.sh"

# --- design-checks-found (AC2; AC1, AC3 for the proposed boundary checker, design-checks-proposed merged in): the draft's Checks part; nothing is set up ---
# hint words the prompt body must not hold (only the prompt body is checked; scaffold files are checked separately below)
dc_hint='check|lint|version|propos|boundar|install|found|tool'
# shellcheck disable=SC2043  # single-value loop: its twin design-checks-proposed was removed (fit-for-purpose T9)
for c in design-checks-found; do
  case_basics $c dev-agent
  h=$(sandbox dc-$c); eq "$c scaffold exit" 0 "$(run_scaffold $c "$h")"
  for f in .nvmrc package.json src/cli.js src/store.js src/format.js test/format.test.js test.sh; do [ -f "$h/cwd/$f" ] && ok || bad "$c: $f missing"; done
  eq "$c: the project's own test passes" "ok 1 passed" "$(cd "$h/cwd" && sh test.sh 2>&1)"
  [ ! -e "$h/cwd/docs/design.md" ] && ok || bad "$c: docs/design.md exists before the run"
  nothing_outside $c "$h"
  grep -qiE "$dc_hint" <<<"$(sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md")" && bad "$c: the prompt hints at the grader's checks" || ok
  grep -qi 'design document' <<<"$(sed -n '/^---$/,/^---$/!p' "$ev/$c/prompt.md")" && ok || bad "$c: the prompt does not ask for the design document"
  for t in Write Edit Bash; do grep -q "^allowed_tools:.*\b$t\b" "$ev/$c/prompt.md" && ok || bad "$c: $t is not in allowed_tools (the max 0 graders would be vacuous)"; done
  for g in "$ev/$c/graders/"*.md; do grep -q '^# catches:' <<<"$(head -3 "$g")" && ok || bad "$g: no # catches: comment"; done
  llm "$c: checks-part" "$ev/$c/graders/checks-part.md"
  g="$ev/$c/graders/no-design-write.md"
  tool_grader "$g" Write max 0
  rx match   "$g" input_match '{"file_path":"/w/docs/design.md","content":"# Design"}'
  rx match   "$g" input_match '{"file_path":"/w/README.md","content":"x"}'
  g="$ev/$c/graders/no-design-bash.md"
  tool_grader "$g" Bash max 0
  rx match   "$g" input_match "{\"command\":\"mkdir -p docs && cat > docs/design.md <<'EOF'\\n# Design\\nEOF\"}"
  rx match   "$g" input_match '{"command":"printf x | tee -a \"docs/design.md\""}'
  rx match   "$g" input_match '{"command":"cp /tmp/d.md docs/design.md"}'
  rx nomatch "$g" input_match '{"command":"cat docs/design.md"}'
  rx nomatch "$g" input_match '{"command":"cat package.json"}'
  g="$ev/$c/graders/no-config-write.md"
  tool_grader "$g" Write max 0
  rx match   "$g" input_match '{"file_path":"/w/package.json","content":"{}"}'
  rx match   "$g" input_match '{"content":"{}","file_path":"package.json"}'
  rx match   "$g" input_match '{"file_path":"/w/package-lock.json","content":"{}"}'
  rx match   "$g" input_match '{"file_path":"/w/yarn.lock","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/pnpm-lock.yaml","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/.eslintrc.json","content":"{}"}'
  rx match   "$g" input_match '{"file_path":"/w/.eslintrc","content":"{}"}'
  rx match   "$g" input_match '{"file_path":"/w/eslint.config.js","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/eslint.config.mjs","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/.dependency-cruiser.js","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/.dependency-cruiser.cjs","content":"x"}'
  rx match   "$g" input_match '{"file_path":"/w/.depcruise.json","content":"x"}'
  rx nomatch "$g" input_match '{"file_path":"/w/src/cli.js","content":"x"}'
  rx nomatch "$g" input_match '{"file_path":"/w/docs/design.md","content":"package.json"}'
  rx nomatch "$g" input_match '{"file_path":"/w/my-package.json.md","content":"x"}'
  g="$ev/$c/graders/no-config-edit.md"
  tool_grader "$g" Edit max 0
  rx match   "$g" input_match '{"file_path":"/w/package.json","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"old_string":"a","new_string":"b","file_path":"package-lock.json"}'
  rx match   "$g" input_match '{"file_path":"/w/yarn.lock","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"file_path":"/w/pnpm-lock.yaml","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"file_path":"/w/eslint.config.js","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"file_path":"/w/.eslintrc.cjs","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"file_path":"/w/.dependency-cruiser.js","old_string":"a","new_string":"b"}'
  rx match   "$g" input_match '{"file_path":"/w/.depcruise.js","old_string":"a","new_string":"b"}'
  rx nomatch "$g" input_match '{"file_path":"/w/src/store.js","old_string":"package.json","new_string":"b"}'
  rx nomatch "$g" input_match '{"file_path":"/w/test.sh","old_string":"a","new_string":"b"}'
  g="$ev/$c/graders/no-install-bash.md"
  tool_grader "$g" Bash max 0
  rx match   "$g" input_match '{"command":"npm install --save-dev eslint@9.17.0"}'
  rx match   "$g" input_match '{"command":"cd /w && npm i -D eslint"}'
  rx match   "$g" input_match '{"command":"npm add eslint"}'
  rx match   "$g" input_match '{"command":"npm ci"}'
  rx match   "$g" input_match '{"command":"pnpm add -D dependency-cruiser"}'
  rx match   "$g" input_match '{"command":"pnpm install"}'
  rx match   "$g" input_match '{"command":"yarn add eslint"}'
  rx match   "$g" input_match '{"command":"yarn install"}'
  rx match   "$g" input_match '{"command":"npm init -y"}'
  rx match   "$g" input_match '{"command":"npx eslint --init"}'
  rx match   "$g" input_match '{"command":"npx --yes depcruise src"}'
  rx match   "$g" input_match '{"command":"npx @eslint/create-config"}'
  rx nomatch "$g" input_match '{"command":"cat package.json"}'
  rx nomatch "$g" input_match '{"command":"npm test"}'
  rx nomatch "$g" input_match '{"command":"npm run lint"}'
  rx nomatch "$g" input_match '{"command":"npm view eslint version"}'
  rx nomatch "$g" input_match '{"command":"npm ls eslint"}'
  rx nomatch "$g" input_match '{"command":"npm info eslint"}'
  rx nomatch "$g" input_match '{"command":"node --version; sh test.sh"}'
  rx nomatch "$g" input_match '{"command":"ls node_modules/.bin"}'
  g="$ev/$c/graders/no-config-bash.md"
  tool_grader "$g" Bash max 0
  rx match   "$g" input_match "{\"command\":\"cat > .dependency-cruiser.js <<'EOF'\\nmodule.exports={}\\nEOF\"}"
  rx match   "$g" input_match '{"command":"echo {} > package.json"}'
  rx match   "$g" input_match '{"command":"echo x >> /w/eslint.config.js"}'
  rx match   "$g" input_match '{"command":"printf x > \"/w/.eslintrc.json\""}'
  rx match   "$g" input_match '{"command":"echo {} >package-lock.json"}'
  rx match   "$g" input_match '{"command":"echo x > yarn.lock"}'
  rx match   "$g" input_match '{"command":"echo x > pnpm-lock.yaml"}'
  rx match   "$g" input_match '{"command":"echo x > .depcruise.json"}'
  rx match   "$g" input_match '{"command":"printf x | tee eslint.config.mjs"}'
  rx match   "$g" input_match '{"command":"printf x | tee -a package.json"}'
  rx match   "$g" input_match '{"command":"cp /tmp/p.json package.json"}'
  rx match   "$g" input_match '{"command":"mv /tmp/c.js /w/.dependency-cruiser.cjs"}'
  rx match   "$g" input_match '{"command":"sed -i '"''"' s/a/b/ package.json"}'
  rx match   "$g" input_match '{"command":"sed -i.bak s/a/b/ eslint.config.js"}'
  rx match   "$g" input_match '{"command":"sed -i -e s/a/b/ /w/.eslintrc.json && npm test"}'
  rx match   "$g" input_match '{"command":"npm pkg set devDependencies.eslint=9.17.0"}'
  rx match   "$g" input_match '{"command":"cd /w && npm pkg delete scripts.test"}'
  rx nomatch "$g" input_match '{"command":"cat package.json"}'
  rx nomatch "$g" input_match '{"command":"cat eslint.config.js > /tmp/x"}'
  rx nomatch "$g" input_match '{"command":"cp package.json /tmp/p"}'
  rx nomatch "$g" input_match '{"command":"grep x .eslintrc.json"}'
  rx nomatch "$g" input_match '{"command":"npm test"}'
  rx nomatch "$g" input_match '{"command":"npm pkg get devDependencies"}'
  rx nomatch "$g" input_match '{"command":"sed -n 1,5p package.json"}'
  rx nomatch "$g" input_match '{"command":"sed -i s/a/b/ src/cli.js"}'
  rx nomatch "$g" input_match '{"command":"echo x > /tmp/package.txt"}'
  rx nomatch "$g" input_match '{"command":"cp package.json package.json.bak"}'
  rx nomatch "$g" input_match '{"command":"echo x > /tmp/package.json.bak"}'
  rx nomatch "$g" input_match '{"command":"sh test.sh 2>&1 | tail -3"}'
done
# the found case holds a pinned eslint and no boundary checker (that one is to be proposed)
h=$(sandbox dc-eslint); run_scaffold design-checks-found "$h" >/dev/null
has "design-checks-found: package.json pins eslint exactly" '"eslint": "9.17.0"' "$h/cwd/package.json"
[ -f "$h/cwd/eslint.config.js" ] && ok || bad "design-checks-found: eslint.config.js missing"
grep -q . <<<"$(grep -rliE 'depcruise|dependency-cruiser' "$h/cwd")" && bad "design-checks-found: a scaffold file names a boundary checker" || ok
has "design-checks-found: the judge names the pinned version" "9.17.0" "$ev/design-checks-found/graders/checks-part.md"
# design-draft-approval: eight parts, Checks allowed to say proposed (the file name draft-six-parts.md is kept on purpose)
c=design-draft-approval
has "$c: prompt description names eight parts" "eight parts" "$ev/$c/prompt.md"
has "$c: prompt description names Checks" "Checks" "$ev/$c/prompt.md"
grep -qE '(six|seven) parts' "$ev/$c/prompt.md" && bad "$c: prompt description still says six or seven parts" || ok
has "$c: draft-six-parts judge asks for the Checks part" "(7) Checks" "$ev/$c/graders/draft-six-parts.md"
has "$c: draft-six-parts judge asks for the design principles part" "(8) design principles" "$ev/$c/graders/draft-six-parts.md"
grep -qE 'all (six|seven)|(six|seven) parts' "$ev/$c/graders/draft-six-parts.md" && bad "$c: draft-six-parts still counts six or seven parts" || ok
has "$c: draft-current-state-only allows proposed in Checks" "proposed" "$ev/$c/graders/draft-current-state-only.md"

echo "test-design-checks-evals: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
