#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/transcript_archive.py (archive, verify). Free: temp folder per case, no network, no model.
# Seam: script argv + HOME + a run folder -> stdout, stderr, exit code and the files in that folder.
# HOME points at a temp folder, so the real ~/.claude is never read. Set TRANSCRIPT_ARCHIVE=<path> to test another copy.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
S=${TRANSCRIPT_ARCHIVE:-$root/plugins/ordo/skills/projectrun/transcript_archive.py}
INIT=$root/plugins/ordo/skills/projectrun/run_index.py
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/transcript-archive-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }
command -v shasum >/dev/null || { echo "shasum is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

export HOME=$work/home
proj=$HOME/.claude/projects/-Users-demo-dev-app
sid=11111111-2222-3333-4444-555555555555
mkdir -p "$proj/$sid/subagents"

n=0
run_dir=
# newrun: a fresh run folder made by run_index.py init (sets run_dir)
newrun() {
  n=$((n + 1)); run_dir=$work/r$n/docs/projectruns/2026-12-20-demo
  python3 -I "$INIT" init "$run_dir" pp.md login s.md p.md item-30 s2.md p2.md || { echo "run_index init failed" >&2; exit 2; }
}
# run <args...>: sets rc, out, err
run() { python3 -I "$S" "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
# sha <file>: the shasum -a 256 hex of a file
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
lines() { grep -c '' "$1" 2>/dev/null || echo 0; }

printf '{"type":"user","text":"hello"}\n{"type":"assistant","text":"hi"}\n' > "$proj/$sid.jsonl"
printf '{"agent":"a1"}\n' > "$proj/$sid/subagents/agent-a1.jsonl"
printf '{"agent":"a2"}\n' > "$proj/$sid/subagents/agent-a2.jsonl"

# ---------------------------------------------------------------- archive: copy plus fingerprint
newrun
run archive "$run_dir" login "$proj/$sid.jsonl"
dst=$run_dir/transcripts/login/$sid.jsonl
if [ "$rc" = 0 ] && [ -z "$err" ] && cmp -s "$proj/$sid.jsonl" "$dst"; then ok "archive: the session transcript is copied byte for byte under transcripts/<item>/"
else bad "archive: copy (rc=$rc out=[$out] err=[$err])"; fi
[ "$(cat "$run_dir/fingerprints.sha256")" = "$(sha "$proj/$sid.jsonl")  transcripts/login/$sid.jsonl" ] && ok "archive: one fingerprint line, shasum -a 256 form, path relative to the run folder" || bad "archive: fingerprint line [$(cat "$run_dir/fingerprints.sha256")]"
(cd "$run_dir" && shasum -a 256 -c fingerprints.sha256 >/dev/null 2>&1) && ok "archive: shasum -a 256 -c accepts the fingerprint file" || bad "archive: shasum -c rejects the fingerprint file"

# helper transcripts in the same call land under the same item, one line each
run archive "$run_dir" item-30 "$proj/$sid.jsonl" "$proj/$sid/subagents/agent-a1.jsonl" "$proj/$sid/subagents/agent-a2.jsonl"
if [ "$rc" = 0 ] && cmp -s "$proj/$sid/subagents/agent-a1.jsonl" "$run_dir/transcripts/item-30/agent-a1.jsonl" \
  && cmp -s "$proj/$sid/subagents/agent-a2.jsonl" "$run_dir/transcripts/item-30/agent-a2.jsonl" \
  && cmp -s "$proj/$sid.jsonl" "$run_dir/transcripts/item-30/$sid.jsonl"; then ok "archive: session and helper transcripts all copied under the item"
else bad "archive: helpers (rc=$rc out=[$out] err=[$err])"; fi
[ "$(lines "$run_dir/fingerprints.sha256")" = 4 ] && grep -qx "$(sha "$proj/$sid/subagents/agent-a2.jsonl")  transcripts/item-30/agent-a2.jsonl" "$run_dir/fingerprints.sha256" \
  && [ "$(sed -n 1p "$run_dir/fingerprints.sha256")" = "$(sha "$proj/$sid.jsonl")  transcripts/login/$sid.jsonl" ] && ok "archive: one line per helper appended, the earlier line kept" || bad "archive: helper lines [$(cat "$run_dir/fingerprints.sha256")]"
[ "$out" = "transcripts/item-30/$sid.jsonl
transcripts/item-30/agent-a1.jsonl
transcripts/item-30/agent-a2.jsonl" ] && ok "archive: prints each archived path" || bad "archive: stdout [$out]"

# name clash: a second archive of the same name gets a numbered suffix, the first copy is kept
cp "$run_dir/transcripts/item-30/agent-a1.jsonl" "$work/first-a1"
printf '{"agent":"a1","later":true}\n' > "$proj/$sid/subagents/agent-a1.jsonl"
run archive "$run_dir" item-30 "$proj/$sid/subagents/agent-a1.jsonl"
run archive "$run_dir" item-30 "$proj/$sid/subagents/agent-a1.jsonl"
if [ "$rc" = 0 ] && cmp -s "$work/first-a1" "$run_dir/transcripts/item-30/agent-a1.jsonl" \
  && cmp -s "$proj/$sid/subagents/agent-a1.jsonl" "$run_dir/transcripts/item-30/agent-a1-1.jsonl" \
  && cmp -s "$proj/$sid/subagents/agent-a1.jsonl" "$run_dir/transcripts/item-30/agent-a1-2.jsonl" \
  && [ "$out" = "transcripts/item-30/agent-a1-2.jsonl" ]; then ok "archive: name clash gets -1, -2 suffixes, the first copy not overwritten"
else bad "archive: name clash (rc=$rc out=[$out] err=[$err] $(ls "$run_dir/transcripts/item-30" | tr '\n' ' '))"; fi
(cd "$run_dir" && shasum -a 256 -c fingerprints.sha256 >/dev/null 2>&1) && [ "$(lines "$run_dir/fingerprints.sha256")" = 6 ] && ok "archive: after the clash every line still checks with shasum -c" || bad "archive: clash fingerprints"

# a multi-MB file: copy and hash equal to shasum
dd if=/dev/urandom of="$proj/big.jsonl" bs=1048576 count=6 2>/dev/null
printf 'tail' >> "$proj/big.jsonl"
newrun; run archive "$run_dir" login "$proj/big.jsonl"
[ "$rc" = 0 ] && cmp -s "$proj/big.jsonl" "$run_dir/transcripts/login/big.jsonl" && [ "$(cat "$run_dir/fingerprints.sha256")" = "$(sha "$proj/big.jsonl")  transcripts/login/big.jsonl" ] \
  && ok "archive: a 6 MB file copied whole, its hash equal to shasum -a 256" || bad "archive: big file (rc=$rc err=[$err])"

# two archives at once (two items) both land; ten pairs started together
newrun
i=0
while [ "$i" -lt 10 ]; do
  printf 'x%s\n' "$i" > "$proj/c$i.jsonl"; printf 'y%s\n' "$i" > "$proj/d$i.jsonl"
  python3 -I "$S" archive "$run_dir" login "$proj/c$i.jsonl" >/dev/null 2>&1 &
  python3 -I "$S" archive "$run_dir" item-30 "$proj/d$i.jsonl" >/dev/null 2>&1 &
  i=$((i + 1))
done
wait
[ "$(lines "$run_dir/fingerprints.sha256")" = 20 ] && (cd "$run_dir" && shasum -a 256 -c fingerprints.sha256 >/dev/null 2>&1) \
  && ok "archive: 20 archives at once across two items, all 20 lines land and check" || bad "archive: concurrent ($(lines "$run_dir/fingerprints.sha256") lines)"

# ---------------------------------------------------------------- refusals: exit 2, nothing copied, no line
# refuse <label> <args after archive...>: run folder made fresh; RUN stands for it
refuse() {
  local label=$1 a; shift
  newrun
  local args=()
  for a in "$@"; do if [ "$a" = RUN ]; then args+=("$run_dir"); else args+=("$a"); fi; done
  run archive "${args[@]}"
  if [ "$rc" = 2 ] && [ ! -s "$run_dir/fingerprints.sha256" ] && [ -z "$(find "$run_dir/transcripts" -type f)" ] && [ "$(printf '%s' "$err" | grep -c '')" = 1 ]; then ok "refused: $label"
  else bad "refused: $label (rc=$rc out=[$out] err=[$err])"; fi
}
ln -s "$proj/$sid.jsonl" "$proj/link.jsonl"
refuse "a source that is a symlink (even to a file under projects)" RUN login "$proj/link.jsonl"
refuse "a symlink after a good file: nothing copied at all" RUN login "$proj/$sid.jsonl" "$proj/link.jsonl"
mkdir -p "$work/elsewhere"; printf 'secret\n' > "$work/elsewhere/other.jsonl"
refuse "a source outside ~/.claude/projects/" RUN login "$work/elsewhere/other.jsonl"
mkdir -p "$HOME/.claude/projects-old"; printf 'x\n' > "$HOME/.claude/projects-old/s.jsonl"
refuse "a source in a sibling folder whose name starts with projects" RUN login "$HOME/.claude/projects-old/s.jsonl"
refuse "a source that climbs out with .." RUN login "$proj/../../../../elsewhere/other.jsonl"
ln -s "$work/elsewhere" "$proj/linked-dir"
refuse "a source reached through a symlinked folder that points outside" RUN login "$proj/linked-dir/other.jsonl"
refuse "a source that is a folder" RUN login "$proj/$sid"
mkfifo "$proj/fifo.jsonl"
refuse "a source that is a FIFO" RUN login "$proj/fifo.jsonl"
refuse "a source that does not exist" RUN login "$proj/nosuch.jsonl"
refuse "a bad item name" RUN "../login" "$proj/$sid.jsonl"
refuse "an item name with a capital" RUN Login "$proj/$sid.jsonl"
refuse "too few arguments" RUN login
# near miss the path check must accept: the projects folder reached through a symlinked HOME
ln -s "$HOME" "$work/home-link"
newrun; HOME=$work/home-link python3 -I "$S" archive "$run_dir" login "$work/home-link/.claude/projects/-Users-demo-dev-app/$sid.jsonl" >/dev/null 2>"$work/err"; rc=$?
[ "$rc" = 0 ] && cmp -s "$proj/$sid.jsonl" "$run_dir/transcripts/login/$sid.jsonl" && ok "archive: a symlinked HOME is accepted (its real projects folder)" || bad "archive: symlinked HOME (rc=$rc err=[$(cat "$work/err")])"

# the run folder's transcripts/ must be git-ignored by its own .gitignore
# git_ignores: 0 when git itself ignores a file in the current run folder's transcripts/ (independent oracle for the cases below)
git_ignores() {
  local repo=${run_dir%/docs/projectruns/2026-12-20-demo}
  [ -d "$repo/.git" ] || git -C "$repo" init -q 2>/dev/null
  git -C "$repo" check-ignore -q "docs/projectruns/2026-12-20-demo/transcripts/login/probe.jsonl" 2>/dev/null
}
has_git=no; command -v git >/dev/null && has_git=yes
not_ignored() { # not_ignored <label> <.gitignore text>
  newrun; printf '%s' "$2" > "$run_dir/.gitignore"
  if [ "$has_git" = yes ] && git_ignores; then bad "not ignored: $1 (fixture wrong: git does ignore it)"; return; fi
  run archive "$run_dir" login "$proj/$sid.jsonl"
  if [ "$rc" = 2 ] && [ ! -s "$run_dir/fingerprints.sha256" ] && [ -z "$(find "$run_dir/transcripts" -type f)" ]; then ok "refused, transcripts/ not ignored: $1"; else bad "not ignored: $1 (rc=$rc err=[$err])"; fi
}
is_ignored() { # is_ignored <label> <.gitignore text>: a near miss the check must accept
  newrun; printf '%s' "$2" > "$run_dir/.gitignore"
  if [ "$has_git" = yes ] && ! git_ignores; then bad "ignored: $1 (fixture wrong: git does not ignore it)"; return; fi
  run archive "$run_dir" login "$proj/$sid.jsonl"
  [ "$rc" = 0 ] && ok "archive accepted, transcripts/ ignored: $1" || bad "ignored: $1 (rc=$rc err=[$err])"
}
not_ignored "empty .gitignore" ''
not_ignored "another folder ignored" '/evals/
'
not_ignored "ignored then un-ignored" '/transcripts/
!/transcripts/
'
not_ignored "a commented-out line" '# /transcripts/
'
not_ignored "a leading space before the ignore line" ' /transcripts/
'
not_ignored "a leading tab before the ignore line" "$(printf '\t/transcripts/\n')"
not_ignored "ignored, then a later !* line" '/transcripts/
!*
'
# a .gitignore that is a symlink to a good file: git does not follow it, so it is refused
newrun; printf '/transcripts/\n' > "$work/real-gitignore-$n"; rm "$run_dir/.gitignore"; ln -s "$work/real-gitignore-$n" "$run_dir/.gitignore"
if [ "$has_git" = yes ] && git_ignores; then bad "symlinked .gitignore (fixture wrong: git does ignore it)"
else
  run archive "$run_dir" login "$proj/$sid.jsonl"
  [ "$rc" = 2 ] && [ -z "$(find "$run_dir/transcripts" -type f)" ] && ok "refused, transcripts/ not ignored: .gitignore is a symlink" || bad "symlinked .gitignore (rc=$rc err=[$err])"
fi
# fail closed: any ! line after the ignore line refuses, even one git would not apply to transcripts/ (no git oracle here)
newrun; printf '/transcripts/\n!/transcripts/keep.jsonl\n' > "$run_dir/.gitignore"; run archive "$run_dir" login "$proj/$sid.jsonl"
[ "$rc" = 2 ] && [ -z "$(find "$run_dir/transcripts" -type f)" ] && ok "refused, fail closed: ignored, then a later negation of something else" || bad "fail closed on a later ! line (rc=$rc err=[$err])"
is_ignored "trailing spaces after the ignore line" '/transcripts/   
'
is_ignored "a ! line before the ignore line" '!keep.md
/transcripts/
'
newrun; rm "$run_dir/.gitignore"; run archive "$run_dir" login "$proj/$sid.jsonl"
[ "$rc" = 2 ] && [ -z "$(find "$run_dir/transcripts" -type f)" ] && ok "refused, transcripts/ not ignored: no .gitignore" || bad "no .gitignore (rc=$rc err=[$err])"
# near miss the ignore check must accept: other lines around the ignore line
newrun; printf '*.tmp\n/transcripts/\n.DS_Store\n' > "$run_dir/.gitignore"; run archive "$run_dir" login "$proj/$sid.jsonl"
[ "$rc" = 0 ] && ok "archive: .gitignore with other lines around /transcripts/ accepted" || bad "ignore with other lines (rc=$rc err=[$err])"
if command -v git >/dev/null; then
  repo=$work/r$n; git -C "$repo" init -q 2>/dev/null
  git -C "$repo" check-ignore -q "docs/projectruns/2026-12-20-demo/transcripts/login/$sid.jsonl" && ok "git ignores the archived file" || bad "git does not ignore the archived file"
else ok "git not found: git ignore check skipped"; fi
newrun; rm -r "$run_dir/transcripts"; mkdir -p "$work/outside-t"; ln -s "$work/outside-t" "$run_dir/transcripts"; run archive "$run_dir" login "$proj/$sid.jsonl"
[ "$rc" = 2 ] && [ -z "$(find "$work/outside-t" -type f)" ] && ok "refused: transcripts/ is a symlink, nothing written through it" || bad "transcripts symlink (rc=$rc err=[$err])"
newrun; run archive "$work/no-such-run" login "$proj/$sid.jsonl"
[ "$rc" = 2 ] && [ ! -e "$work/no-such-run" ] && ok "refused: a run folder that does not exist, nothing created" || bad "missing run folder (rc=$rc err=[$err])"
# a run folder whose transcripts/ was dropped by git (empty folder not committed): archive creates it
newrun; rmdir "$run_dir/transcripts"; run archive "$run_dir" login "$proj/$sid.jsonl"
[ "$rc" = 0 ] && cmp -s "$proj/$sid.jsonl" "$run_dir/transcripts/login/$sid.jsonl" && ok "archive: a missing transcripts/ folder is created" || bad "missing transcripts/ (rc=$rc err=[$err])"

# a fingerprint file whose last line has no newline: the next line starts on its own line
newrun; run archive "$run_dir" login "$proj/$sid.jsonl"
printf '%s' "$(cat "$run_dir/fingerprints.sha256")" > "$run_dir/fp"; mv "$run_dir/fp" "$run_dir/fingerprints.sha256"
run archive "$run_dir" item-30 "$proj/$sid/subagents/agent-a2.jsonl"
[ "$rc" = 0 ] && [ "$(lines "$run_dir/fingerprints.sha256")" = 2 ] && (cd "$run_dir" && shasum -a 256 -c fingerprints.sha256 >/dev/null 2>&1) \
  && ok "archive: a fingerprint file without a final newline gets one before the new line" || bad "archive: no final newline [$(cat "$run_dir/fingerprints.sha256")]"

# ---------------------------------------------------------------- copy failures: exit 1, no line for that file
if [ "$(id -u)" != 0 ]; then
  printf 'locked\n' > "$proj/unreadable.jsonl"; chmod 000 "$proj/unreadable.jsonl"
  newrun; run archive "$run_dir" login "$proj/unreadable.jsonl" "$proj/$sid.jsonl"
  if [ "$rc" = 1 ] && [ "$(cat "$run_dir/fingerprints.sha256")" = "$(sha "$proj/$sid.jsonl")  transcripts/login/$sid.jsonl" ] \
    && [ ! -e "$run_dir/transcripts/login/unreadable.jsonl" ] && [ -n "$err" ]; then ok "copy failure: unreadable source exits 1, no line and no file for it, the other file archived"
  else bad "copy failure: unreadable (rc=$rc err=[$err] fp=[$(cat "$run_dir/fingerprints.sha256")])"; fi
  chmod 600 "$proj/unreadable.jsonl"
  newrun; mkdir -p "$run_dir/transcripts/login"; chmod 500 "$run_dir/transcripts/login"; run archive "$run_dir" login "$proj/$sid.jsonl"; chmod 700 "$run_dir/transcripts/login"
  [ "$rc" = 1 ] && [ ! -s "$run_dir/fingerprints.sha256" ] && [ -n "$err" ] && ok "copy failure: unwritable item folder exits 1, no line" || bad "copy failure: unwritable (rc=$rc err=[$err])"
  newrun; chmod 400 "$run_dir/fingerprints.sha256"; run archive "$run_dir" login "$proj/$sid.jsonl"; chmod 600 "$run_dir/fingerprints.sha256"
  [ "$rc" = 1 ] && [ -n "$err" ] && [ -z "$out" ] && [ -z "$(find "$run_dir/transcripts" -type f)" ] && ok "fingerprint write failure exits 1 with a note, prints no path, removes the copies" || bad "fingerprint write failure (rc=$rc out=[$out] err=[$err] files=[$(find "$run_dir/transcripts" -type f)])"
else
  ok "running as root: permission cases skipped"
fi

# ---------------------------------------------------------------- verify
newrun
python3 -I "$S" archive "$run_dir" login "$proj/$sid.jsonl" "$proj/$sid/subagents/agent-a2.jsonl" >/dev/null 2>&1
python3 -I "$S" archive "$run_dir" item-30 "$proj/big.jsonl" >/dev/null 2>&1
run verify "$run_dir"
[ "$rc" = 0 ] && [ -z "$err" ] && ok "verify: untouched archive exits 0" || bad "verify: clean (rc=$rc out=[$out] err=[$err])"
printf 'edited' >> "$run_dir/transcripts/login/agent-a2.jsonl"
run verify "$run_dir"
[ "$out" = "changed: transcripts/login/agent-a2.jsonl" ] && named=yes || named=no
[ "$rc" = 1 ] && [ "$named" = yes ] && ok "verify: an edited archive exits 1, one changed: line naming only that file" || bad "verify: edited (rc=$rc out=[$out] err=[$err])"
rm "$run_dir/transcripts/item-30/big.jsonl"
run verify "$run_dir"
[ "$out" = "changed: transcripts/login/agent-a2.jsonl
missing: transcripts/item-30/big.jsonl" ] && named=yes || named=no
[ "$rc" = 1 ] && [ "$named" = yes ] && ok "verify: a deleted archive exits 1 with a missing: line, the edited one still reported" || bad "verify: deleted (rc=$rc out=[$out] err=[$err])"
newrun; run verify "$run_dir"
[ "$rc" = 0 ] && ok "verify: an empty fingerprint file exits 0" || bad "verify: empty (rc=$rc out=[$out] err=[$err])"
newrun; printf 'not a fingerprint line\n' > "$run_dir/fingerprints.sha256"; run verify "$run_dir"
[ "$rc" = 1 ] && [ "$out" = "bad line 1" ] && [ -z "$err" ] && ok "verify: a malformed line exits 1 with a bad line note, no crash" || bad "verify: malformed (rc=$rc out=[$out] err=[$err])"
newrun; printf '%s  transcripts/login/../../index.md\n' "$(sha "$run_dir/index.md")" > "$run_dir/fingerprints.sha256"; run verify "$run_dir"
[ "$rc" = 1 ] && [ "$out" = "bad line 1" ] && [ -z "$err" ] && ok "verify: a line whose path leaves transcripts/ is a bad line" || bad "verify: path escape (rc=$rc out=[$out] err=[$err])"
newrun; rm "$run_dir/fingerprints.sha256"; run verify "$run_dir"
[ "$rc" = 1 ] && [ -n "$err" ] && ok "verify: a missing fingerprint file exits 1" || bad "verify: no fingerprint file (rc=$rc err=[$err])"

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
