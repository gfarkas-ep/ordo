#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/decision_log.py (append). Free: temp run folders, no network, no model.
# Seam: script argv + an excerpt file + a run folder -> stdout (the trailer), stderr, exit code and the files in the run folder.
# The fake secrets are built from parts at run time, so this file holds no whole token, and each is plainly fake.
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
D=${DECISION_LOG:-$root/plugins/ordo/skills/projectrun/decision_log.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/decision-log-test.XXXXXX")
cleanup() {
  if [ -n "${work:-}" ] && [ -d "$work" ] && [ "${work#"$tmp_root"/}" != "$work" ]; then
    chmod -R u+rwx "$work" 2>/dev/null || true
    rm -r "$work"
  fi
}
trap cleanup EXIT

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 2; }

pass=0
fail=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }

n=0
run_dir=
newrun() { n=$((n + 1)); run_dir=$work/docs/projectruns/2026-12-20-run$n; mkdir -p "$run_dir"; }
printf 'Plan line 42: "T1d Decision log"\nreview finding: keep it small\n' > "$work/ctx.txt"
# app <run> <excerpt-file> [choice]: one append with fixed fields; sets rc, out, err
app() {
  python3 -I "$D" append "$1" --item "item 30" --task "T1d" --plan-line "docs/plans/p.md:42" \
    --choice "${3:-took the recommended reading}" --asked "which reading of AC18 to use" \
    --pointer "docs/specs/s.md:29" --pointer "review round 2, finding 3" --excerpt "$2" \
    </dev/null >"$work/out" 2>"$work/err"
  rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
}
ids() { grep -E '^## D-[0-9]+$' "$run_dir/decisions.md" 2>/dev/null | sed 's/^## //' | tr '\n' ' '; }

# ---------------------------------------------------------------- one entry: format, excerpt, trailer
newrun; app "$run_dir" "$work/ctx.txt"
[ "$rc" = 0 ] && [ "$out" = "Decision: D-1" ] && ok "first append: exit 0, prints exactly the trailer 'Decision: D-1'" || bad "first append (rc=$rc out=[$out] err=[$err])"
entry=$(sed -n '/^## D-1$/,$p' "$run_dir/decisions.md" 2>/dev/null | sed 's/^- Time: [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/- Time: <t>/')
expect='## D-1

- Time: <t>
- Item: item 30
- Task: T1d
- Plan line: docs/plans/p.md:42
- Choice: took the recommended reading
- Normal flow would have asked: which reading of AC18 to use
- Context: [excerpts/D-1.md](excerpts/D-1.md)
- Pointers: docs/specs/s.md:29; review round 2, finding 3'
[ "$entry" = "$expect" ] && ok "entry holds every field in order, time in UTC" || bad "entry format: [$entry]"
exc=$(cat "$run_dir/excerpts/D-1.md" 2>/dev/null)
[ "$exc" = '# D-1 context

Plan line 42: "T1d Decision log"
review finding: keep it small' ] && ok "excerpt written to excerpts/D-1.md word for word" || bad "excerpt: [$exc]"

# ---------------------------------------------------------------- IDs increase within a run; another run starts at D-1
app "$run_dir" "$work/ctx.txt" "second"; t2=$out
app "$run_dir" "$work/ctx.txt" "third"; t3=$out
[ "$t2" = "Decision: D-2" ] && [ "$t3" = "Decision: D-3" ] && [ "$(ids)" = "D-1 D-2 D-3 " ] && ok "IDs increase within a run: D-1 D-2 D-3, in order" || bad "IDs in a run: t2=[$t2] t3=[$t3] ids=[$(ids)]"
[ -f "$run_dir/excerpts/D-2.md" ] && [ -f "$run_dir/excerpts/D-3.md" ] && ok "one excerpt per entry" || bad "excerpts: $(ls "$run_dir/excerpts")"
first=$run_dir
newrun; app "$run_dir" "$work/ctx.txt"
[ "$out" = "Decision: D-1" ] && [ "$(ids)" = "D-1 " ] && ok "a second run starts at D-1 (no cross-run counter)" || bad "second run (out=[$out] ids=[$(ids)])"
run_dir=$first; [ "$(ids)" = "D-1 D-2 D-3 " ] && ok "the first run's log is untouched by the second" || bad "first run changed: $(ids)"
# a field cannot forge a heading: newlines are flattened
newrun; python3 -I "$D" append "$run_dir" --item $'x\n## D-9' --task t --plan-line p --choice c --asked a --excerpt "$work/ctx.txt" </dev/null >/dev/null 2>&1
app "$run_dir" "$work/ctx.txt"
[ "$(ids)" = "D-1 D-2 " ] && [ "$out" = "Decision: D-2" ] && ok "a newline in a field does not make a heading" || bad "forged heading (ids=[$(ids)] out=[$out])"
# a run folder as run_index.py init leaves it (decisions.md holding only "# Decision log", an empty excerpts/): the entry goes in under that heading
newrun; printf '# Decision log\n' > "$run_dir/decisions.md"; mkdir "$run_dir/excerpts"
app "$run_dir" "$work/ctx.txt"
[ "$out" = "Decision: D-1" ] && [ "$(head -3 "$run_dir/decisions.md")" = $'# Decision log\n\n## D-1' ] && [ "$(grep -c '^# Decision log$' "$run_dir/decisions.md")" = 1 ] && [ -f "$run_dir/excerpts/D-1.md" ] && ok "initialised run folder: D-1 under the one existing heading" || bad "initialised run folder (out=[$out] log=[$(cat "$run_dir/decisions.md")])"
# an excerpt left by a killed append (no log entry) keeps its ID: the next entry takes D-2 and the orphan is untouched
newrun; mkdir "$run_dir/excerpts"; printf 'orphan\n' > "$run_dir/excerpts/D-1.md"
app "$run_dir" "$work/ctx.txt"
[ "$out" = "Decision: D-2" ] && [ "$(cat "$run_dir/excerpts/D-1.md")" = orphan ] && ok "orphan excerpt D-1: next entry is D-2, orphan kept" || bad "orphan excerpt (out=[$out] D-1=[$(cat "$run_dir/excerpts/D-1.md")])"
# no pointers: the line says none
newrun; python3 -I "$D" append "$run_dir" --item i --task t --plan-line p --choice c --asked a --excerpt "$work/ctx.txt" </dev/null >/dev/null 2>&1
grep -qx -- '- Pointers: none' "$run_dir/decisions.md" && ok "no --pointer: 'Pointers: none'" || bad "no pointers line: $(grep Pointers "$run_dir/decisions.md")"
# excerpt from stdin with -
newrun; printf 'quoted from stdin\n' | python3 -I "$D" append "$run_dir" --item i --task t --plan-line p --choice c --asked a --excerpt - >"$work/out" 2>/dev/null
[ "$(cat "$work/out")" = "Decision: D-1" ] && [ "$(tail -1 "$run_dir/excerpts/D-1.md")" = "quoted from stdin" ] && ok "--excerpt - reads stdin" || bad "excerpt from stdin"

# ---------------------------------------------------------------- planted fake secrets are redacted in the entry and the excerpt
aws_key="AKIA""FAKE0EXAMPLE0000"
gh_tok="ghp""_FAKE0FAKE0FAKE0FAKE0FAKE0FAKE0FAKE0X"
printf 'test output:\nexport AWS_SECRET_ACCESS_KEY=FAKE%s\nid %s\n' "s3cretEXAMPLE0000" "$aws_key" > "$work/secret-ctx.txt"
newrun
python3 -I "$D" append "$run_dir" --item "item 30" --task T1d --plan-line p --choice "used token $gh_tok" --asked "set DB_PASSWORD=FAKE""s3cretEXAMPLE0000 or not" \
  --pointer "key $aws_key" --excerpt "$work/secret-ctx.txt" </dev/null >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
[ "$rc" = 0 ] && [ "$out" = "Decision: D-1" ] && ok "append with secrets: exit 0, trailer printed" || bad "append with secrets (rc=$rc out=[$out] err=[$err])"
leak=$(grep -rlF -e "$aws_key" -e "$gh_tok" -e "s3cretEXAMPLE0000" "$run_dir" 2>/dev/null)
[ -z "$leak" ] && ok "no planted secret anywhere in the run folder" || bad "secret written to: $leak"
grep -qxF -- '- Choice: used token <REDACTED>' "$run_dir/decisions.md" && grep -qxF -- '- Pointers: key <REDACTED>' "$run_dir/decisions.md" && grep -qxF -- '- Normal flow would have asked: set DB_PASSWORD=<REDACTED> or not' "$run_dir/decisions.md" && ok "entry: secrets replaced with <REDACTED>, rest kept" || bad "entry redaction: $(cat "$run_dir/decisions.md")"
[ "$(cat "$run_dir/excerpts/D-1.md")" = '# D-1 context

test output:
export AWS_SECRET_ACCESS_KEY=<REDACTED>
id <REDACTED>' ] && ok "excerpt: secrets replaced with <REDACTED>, rest kept" || bad "excerpt redaction: $(cat "$run_dir/excerpts/D-1.md")"
case "$err$out" in *"$aws_key"*|*"$gh_tok"*|*s3cretEXAMPLE*) bad "a secret was printed";; *) ok "no secret printed";; esac
case "$err" in *redacted*) ok "the redaction is named on stderr";; *) bad "no redaction note (err=[$err])";; esac

# ---------------------------------------------------------------- concurrent appends never share an ID (run-folder lock)
# concurrent <script> <count>: 0 when every append exits 0 and the log holds D-1..D-count once each, with one excerpt each
concurrent() {
  newrun
  local i pids="" rcs=0 p
  for i in $(seq 1 "$2"); do
    python3 -I "$1" append "$run_dir" --item "item $i" --task t --plan-line p --choice "c$i" --asked a --excerpt "$work/ctx.txt" \
      </dev/null >"$work/c$i.out" 2>/dev/null &
    pids="$pids $!"
  done
  for p in $pids; do wait "$p" || rcs=$((rcs + 1)); done
  local want; want=$(for i in $(seq 1 "$2"); do printf 'D-%d ' "$i"; done)
  local got; got=$(grep -E '^## D-[0-9]+$' "$run_dir/decisions.md" 2>/dev/null | sed 's/^## //' | sort -t- -k2 -n | tr '\n' ' ')
  local trailers; trailers=$(cat "$work"/c*.out | sort -u | grep -c '^Decision: D-')
  [ "$rcs" = 0 ] && [ "$got" = "$want" ] && [ "$trailers" = "$2" ] && [ "$(find "$run_dir/excerpts" -name 'D-*.md' | wc -l | tr -d ' ')" = "$2" ]
}
rm -f "$work"/c*.out
if concurrent "$D" 8; then ok "8 appends started at once: 8 different IDs D-1..D-8, 8 trailers, 8 excerpts"; else bad "concurrent appends: $(ids)"; fi

# ---------------------------------------------------------------- failures: non-zero, no trailer, no half entry
refused() { # refused <label>: rc 2, no trailer on stdout
  if [ "$rc" = 2 ] && [ -z "$out" ] && [ -n "$err" ] && ! printf '%s' "$err" | grep -q Traceback; then ok "fails: $1"
  else bad "fails: $1 (rc=$rc out=[$out] err=[$err])"; fi
}
snap() { (cd "$run_dir" && find . -exec ls -ld {} + 2>/dev/null | awk '{print $1, $NF}'; cat decisions.md 2>/dev/null; cat excerpts/* 2>/dev/null) | cksum; }
newrun; app "$work/no-such-run" "$work/ctx.txt"; refused "missing run folder"
[ ! -e "$work/no-such-run" ] && ok "missing run folder: not created" || bad "missing run folder was created"
newrun; app "$run_dir" "$work/no-such-excerpt"; refused "missing excerpt file"
[ -z "$(ls -A "$run_dir")" ] && ok "missing excerpt: run folder left empty" || bad "missing excerpt wrote: $(ls -A "$run_dir")"
: > "$work/empty.txt"; newrun; app "$run_dir" "$work/empty.txt"; refused "empty excerpt"
newrun; python3 -I "$D" append "$run_dir" --item " " --task t --plan-line p --choice c --asked a --excerpt "$work/ctx.txt" </dev/null >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); refused "blank --item"
[ -z "$(ls -A "$run_dir")" ] && ok "blank field: nothing written" || bad "blank field wrote: $(ls -A "$run_dir")"
newrun; mkdir "$run_dir/decisions.md"; app "$run_dir" "$work/ctx.txt"; refused "decisions.md is a folder"
[ ! -e "$run_dir/excerpts" ] && ok "decisions.md a folder: no excerpt" || bad "decisions.md a folder: excerpt written"
# the scanner cannot be loaded: nothing is written un-scanned
mkdir -p "$work/alone"; cp "$D" "$work/alone/decision_log.py"
newrun; python3 -I "$work/alone/decision_log.py" append "$run_dir" --item i --task t --plan-line p --choice c --asked a --excerpt "$work/ctx.txt" </dev/null >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); refused "secret_scan.py missing"
[ -z "$(ls -A "$run_dir")" ] && ok "scanner missing: nothing written" || bad "scanner missing wrote: $(ls -A "$run_dir")"
if [ "$(id -u)" != 0 ]; then
  # the log cannot be written (run folder read-only, excerpts/ writable): the excerpt written first is taken back
  newrun; app "$run_dir" "$work/ctx.txt"; before=$(snap); chmod 555 "$run_dir"
  app "$run_dir" "$work/ctx.txt"; refused "decisions.md cannot be written"
  chmod 755 "$run_dir"
  [ "$(snap)" = "$before" ] && [ ! -e "$run_dir/excerpts/D-2.md" ] && ok "failed log write: no D-2 excerpt, log and folder as before" || bad "failed log write left: $(ls -A "$run_dir" "$run_dir/excerpts")"
  [ -z "$(find "$run_dir" -name '.decision-log-*')" ] && ok "failed log write: no temp file left" || bad "temp file left"
  # the excerpt cannot be written: the log is not touched
  newrun; app "$run_dir" "$work/ctx.txt"; before=$(snap); chmod 555 "$run_dir/excerpts"
  app "$run_dir" "$work/ctx.txt"; refused "excerpt cannot be written"
  chmod 755 "$run_dir/excerpts"
  [ "$(snap)" = "$before" ] && ok "failed excerpt write: log and folder as before" || bad "failed excerpt write changed the run folder"
  # the log cannot be read
  newrun; app "$run_dir" "$work/ctx.txt"; chmod 000 "$run_dir/decisions.md"
  app "$run_dir" "$work/ctx.txt"; refused "decisions.md cannot be read"
  chmod 644 "$run_dir/decisions.md"
  [ ! -e "$run_dir/excerpts/D-2.md" ] && ok "unreadable log: no new excerpt" || bad "unreadable log: excerpt written"
else
  ok "running as root: permission cases skipped"
fi

# ---------------------------------------------------------------- add-commit: a landed commit's hash added to an existing entry (AC18)
h1=0123456789abcdef0123456789abcdef01234567
h2=89abcdef0123456789abcdef0123456789abcdef
h3=$(printf 'f%.0s' $(seq 1 64))  # a SHA-256 repository's full hash
# ac <run> <id> <hash>: one add-commit; sets rc, out, err
ac() { python3 -I "$D" add-commit "$@" </dev/null >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
block() { sed -n "/^## $1\$/,/^## D-/p" "$run_dir/decisions.md" | sed '/^## D-/{1!d;}'; }
newrun; app "$run_dir" "$work/ctx.txt"; app "$run_dir" "$work/ctx.txt" "second"
d2_before=$(block D-2)
ac "$run_dir" D-1 "$h1"
[ "$rc" = 0 ] && [ -z "$out" ] && ok "add-commit: exit 0, nothing on stdout" || bad "add-commit (rc=$rc out=[$out] err=[$err])"
[ "$(block D-1 | grep -A1 '^- Pointers:' | tail -1)" = "- Commits: $h1" ] && ok "add-commit: '- Commits: <hash>' right after the Pointers line" || bad "add-commit line: [$(block D-1)]"
[ "$(block D-2)" = "$d2_before" ] && ok "add-commit: the other entry is untouched" || bad "D-2 changed: [$(block D-2)]"
ac "$run_dir" D-1 "$h2"
[ "$rc" = 0 ] && [ "$(grep -c '^- Commits:' "$run_dir/decisions.md")" = 1 ] && grep -qxF -- "- Commits: $h1; $h2" "$run_dir/decisions.md" && ok "a second hash joins the same Commits line" || bad "second hash (rc=$rc log=[$(cat "$run_dir/decisions.md")])"
ac "$run_dir" D-2 "$h1"
[ "$rc" = 0 ] && [ "$(block D-2 | grep '^- Commits:')" = "- Commits: $h1" ] && ok "the same commit may name a second entry (two trailers)" || bad "same hash, other entry (rc=$rc D-2=[$(block D-2)])"
ac "$run_dir" D-2 "$h3"
[ "$rc" = 0 ] && grep -qxF -- "- Commits: $h1; $h3" "$run_dir/decisions.md" && ok "a 64-character hash is taken" || bad "sha256 hash (rc=$rc err=[$err])"
app "$run_dir" "$work/ctx.txt" "third"
[ "$out" = "Decision: D-3" ] && [ "$(ids)" = "D-1 D-2 D-3 " ] && ok "append after add-commit: next ID D-3" || bad "append after add-commit (out=[$out] ids=[$(ids)])"
# refusals: exit 2, no stdout, the log byte for byte as before
before=$(cksum < "$run_dir/decisions.md")
ac_refused() { # ac_refused <label> <id> <hash>
  ac "$run_dir" "$2" "$3"
  refused "add-commit $1"
  [ "$(cksum < "$run_dir/decisions.md")" = "$before" ] && ok "add-commit $1: log unchanged" || bad "add-commit $1: log changed"
}
# a hash the entry already names (a rerun after a restart): exit 0, said on stdout, the log byte for byte as before
ac "$run_dir" D-1 "$h2"
[ "$rc" = 0 ] && [ "$out" = "decision_log: D-1 already names $h2; nothing changed" ] && [ "$(cksum < "$run_dir/decisions.md")" = "$before" ] && ok "add-commit duplicate: exit 0 no-op, said so" || bad "add-commit duplicate (rc=$rc out=[$out] err=[$err])"
ac_refused "unknown ID" D-7 "$h2"
ac_refused "ID with a leading zero" D-01 "$h3"
ac_refused "ID without D-" 1 "$h3"
ac_refused "short hash" D-1 0123456
ac_refused "upper-case hash" D-1 "$(printf '%s' "$h3" | tr f F)"
ac_refused "41-character hash" D-1 "${h1}0"
ac_refused "non-hex hash" D-1 "${h1%?}g"
ac_refused "empty hash" D-1 ""
[ -z "$(find "$run_dir" -name '.decision-log-*')" ] && ok "add-commit refusals: no temp file left" || bad "temp file left"
# an ID that only appears inside a field value is no entry
newrun; python3 -I "$D" append "$run_dir" --item i --task t --plan-line p --choice "see D-4" --asked a --excerpt "$work/ctx.txt" </dev/null >/dev/null 2>&1
before=$(cksum < "$run_dir/decisions.md"); ac_refused "ID named only in a field" D-4 "$h1"
newrun; ac "$run_dir" D-1 "$h1"; refused "add-commit with no decisions.md"
[ -z "$(ls -A "$run_dir")" ] && ok "add-commit with no log: nothing created" || bad "add-commit with no log wrote: $(ls -A "$run_dir")"
ac "$work/no-such-run" D-1 "$h1"; refused "add-commit on a missing run folder"
# eight add-commits at once on one entry: every hash once (run-folder lock)
newrun; app "$run_dir" "$work/ctx.txt"; pids=""; acrc=0
for i in 1 2 3 4 5 6 7 8; do
  python3 -I "$D" add-commit "$run_dir" D-1 "${h1%?}$i" </dev/null >/dev/null 2>&1 &
  pids="$pids $!"
done
for p in $pids; do wait "$p" || acrc=$((acrc + 1)); done
got=$(grep '^- Commits:' "$run_dir/decisions.md" | sed 's/^- Commits: //' | tr ';' '\n' | tr -d ' ' | sort | tr '\n' ' ')
want=$(for i in 1 2 3 4 5 6 7 8; do printf '%s ' "${h1%?}$i"; done)
[ "$acrc" = 0 ] && [ "$got" = "$want" ] && ok "8 add-commits at once: all 8 hashes on the entry, once each" || bad "concurrent add-commit (rc=$acrc got=[$got])"
if [ "$(id -u)" != 0 ]; then
  newrun; app "$run_dir" "$work/ctx.txt"; before=$(snap); chmod 555 "$run_dir"
  ac "$run_dir" D-1 "$h1"; refused "add-commit when decisions.md cannot be written"
  chmod 755 "$run_dir"
  [ "$(snap)" = "$before" ] && [ -z "$(find "$run_dir" -name '.decision-log-*')" ] && ok "failed add-commit write: log as before, no temp file" || bad "failed add-commit write changed the run folder"
fi

# ---------------------------------------------------------------- --excerpt-audit: the excerpt of a blocked call from the audit file (AC46, AC20)
# The run never types a blocked call's text: the script reads audit line <n> itself (the file audit.py path names, under
# $HOME) and writes its tool and input, secret-scanned and cut, as the excerpt.
A=${AUDIT_PY:-$root/plugins/ordo/skills/projectrun/audit.py}
hd=$root/plugins/ordo/skills/projectrun
export HOME=$work/home; mkdir -p "$HOME"
blocked='cd /x && git branch --show-current'
# mkaudit <run-folder> <secret-input>: line 1 genesis, 2 a blocked Bash call, 3 its outcome, 4 a call whose input holds a secret, 5 its outcome, 6 a call with a long input
mkaudit() {
  local f; f=$(python3 -I "$A" path "$1"); mkdir -p "$(dirname "$f")"
  { jq -nc '{type:"genesis",prev:""}'
    jq -nc --arg c "$blocked" '{type:"call",tool:"Bash",input:$c,tool_use_id:"toolu_a1",agent_id:"",cwd:"/x",prev:"p"}'
    jq -nc '{type:"outcome",tool_use_id:"toolu_a1",outcome:"denied",guard:"guard_bash",rule:"run-option",prev:"p"}'
    jq -nc --arg c "$2" '{type:"call",tool:"Edit",input:$c,tool_use_id:"toolu_a2",agent_id:"",cwd:"/x",prev:"p"}'
    jq -nc '{type:"outcome",tool_use_id:"toolu_a2",outcome:"denied",guard:"guard_bash",rule:"run-path",prev:"p"}'
    jq -nc --arg c "$(printf 'x%.0s' $(seq 1 3000))" '{type:"call",tool:"Bash",input:$c,tool_use_id:"toolu_a3",agent_id:"",cwd:"/x",prev:"p"}'
  } > "$f"
}
# appa <run> <line> [extra args]: one append with --excerpt-audit
appa() {
  local r=$1 l=$2; shift 2
  python3 -I "$D" append "$r" --item "item 30" --task audit --plan-line p --choice "blocked call: Bash denied (rule run-option), audit line $l, tool_use_id toolu_a1" \
    --asked "the yes the blocked call would have needed" --excerpt-audit "$l" "$@" </dev/null >"$work/out" 2>"$work/err"
  rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err")
}
newrun; mkaudit "$run_dir" "/x/notes.md AKIA""FAKE0EXAMPLE0000 and DB_PASSWORD=FAKE""s3cretEXAMPLE0000"
appa "$run_dir" 2
[ "$rc" = 0 ] && [ "$out" = "Decision: D-1" ] && ok "--excerpt-audit: exit 0, the trailer" || bad "excerpt-audit (rc=$rc out=[$out] err=[$err])"
[ "$(cat "$run_dir/excerpts/D-1.md")" = "# D-1 context

Bash
$blocked" ] && ok "the excerpt is the tool and the input of audit line 2" || bad "audit excerpt: [$(cat "$run_dir/excerpts/D-1.md")]"
appa "$run_dir" 4
leak=$(grep -rlF -e "AKIA""FAKE0EXAMPLE0000" -e "s3cretEXAMPLE0000" "$run_dir" 2>/dev/null)
[ "$rc" = 0 ] && [ -z "$leak" ] && grep -qF '<REDACTED>' "$run_dir/excerpts/D-2.md" && grep -qF '/x/notes.md' "$run_dir/excerpts/D-2.md" && ok "a secret in the audit input is redacted in the excerpt, the rest kept" || bad "audit secret (rc=$rc leak=[$leak] $(cat "$run_dir/excerpts/D-2.md"))"
case "$err$out" in *s3cretEXAMPLE*) bad "a secret was printed";; *) ok "no audit secret printed";; esac
appa "$run_dir" 6
[ "$rc" = 0 ] && [ "$(wc -c < "$run_dir/excerpts/D-3.md")" -lt 1500 ] && ok "a long input is cut to a fixed length" || bad "long input: $(wc -c < "$run_dir/excerpts/D-3.md") bytes"
# near misses: nothing is appended and the log is as before
before=$(snap)
appa "$run_dir" 99; refused "audit line past the end of the file"
appa "$run_dir" 3; refused "audit line that is an outcome, not a call"
appa "$run_dir" 1; refused "audit line that is the genesis"
appa "$run_dir" 0; refused "audit line 0"
appa "$run_dir" abc; refused "audit line not a number"
[ "$(snap)" = "$before" ] && ok "refused audit lines: the log and excerpts are as before" || bad "a refused --excerpt-audit wrote"
newrun; mkaudit "$run_dir" x; rm -f "$(python3 -I "$A" path "$run_dir")"
appa "$run_dir" 2; refused "audit file missing"
[ -z "$(ls -A "$run_dir")" ] && ok "audit file missing: nothing written" || bad "missing audit file wrote: $(ls -A "$run_dir")"
case "$err" in *audit*) ok "the failure line names the audit file";; *) bad "failure line: [$err]";; esac
# --excerpt and --excerpt-audit are exclusive; one of them is required
newrun; mkaudit "$run_dir" x
appa "$run_dir" 2 --excerpt -; refused "both --excerpt and --excerpt-audit"
python3 -I "$D" append "$run_dir" --item i --task t --plan-line p --choice c --asked a </dev/null >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); refused "neither --excerpt nor --excerpt-audit"
[ -z "$(ls -A "$run_dir")" ] && ok "exclusive options: nothing written" || bad "exclusive options wrote: $(ls -A "$run_dir")"

# the run guard allows the exact reconcile command the run types for a block: no cascade (AC46)
rp=$(mkdir -p "$work/rp" && cd "$work/rp" && pwd -P)
rf=$rp/docs/projectruns/2026-12-20-shop
mkdir -p "$rf" "$rp/docs/plans"
printf '# Project run 2026-12-20-shop\n\nProject plan: docs/plans/2026-12-20-shop.md\n\n## Status\n' > "$rf/index.md"
printf '# Plan: shop\n\n## Items\n1. search.\n\nTarget branch: `main`\n\n## Changes after the panel\nok\n' > "$rp/docs/plans/2026-12-20-shop.md"
(cd "$rp" && git init -q -b main . && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init &&
  git branch projectrun/2026-12-20-shop && git worktree add -q .claude/worktrees/run projectrun/2026-12-20-shop) || { echo "guard fixture: git failed" >&2; exit 2; }
mkaudit "$rf" x
guard=$root/plugins/ordo/hooks/guard_bash.py
# gverdict <cwd> <command>: the guard's answer in run mode, allow or the rule it denies with
gverdict() {
  local payload g
  payload=$(jq -nc --arg c "$2" --arg d "$1" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d}')
  g=$(printf '%s' "$payload" | ORDO_PROJECTRUN="$rf" HOME="$HOME" TMPDIR="$work/tmp" python3 "$guard" 2>/dev/null)
  if [ -z "$g" ]; then echo allow; else jq -r '.hookSpecificOutput.permissionDecisionReason' <<<"$g" | sed -n 's/.*rule \([a-z-]*\).*/\1/p' | head -1; fi
}
reconcile="python3 -I $hd/decision_log.py append $rf --item run --task audit --plan-line \"docs/plans/p.md: Blocked-call limit 5 per item\" --choice \"blocked call: Bash denied (rule run-option), audit line 2, tool_use_id toolu_a1, agent run session\" --asked \"the allow rule or the yes the blocked call would have needed\" --excerpt-audit 2"
[ "$(gverdict "$rp" "$reconcile")" = allow ] && ok "run guard: the reconcile command for the blocked 'cd /x && git branch --show-current' is allowed" || bad "guard on the reconcile command: $(gverdict "$rp" "$reconcile")"
[ "$(gverdict "$rp" "echo '$blocked' | python3 -I $hd/decision_log.py append $rf --item run --task audit --plan-line p --choice c --asked a --excerpt -")" != allow ] && ok "run guard: quoting the blocked call on the command line is still denied (the near miss that cascaded)" || bad "guard allowed the quoted blocked call"
(cd "$rp" && python3 -I "$D" append "$rf" --item run --task audit --plan-line p --choice c --asked a --excerpt-audit 2 </dev/null >"$work/out" 2>&1); [ "$(cat "$work/out")" = "Decision: D-1" ] && ok "the allowed reconcile command runs: D-1 written" || bad "reconcile run: $(cat "$work/out")"

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
