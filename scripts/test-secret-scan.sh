#!/bin/bash
# Tests for plugins/ordo/skills/projectrun/secret_scan.py. Free: temp folder per run, no network, no model.
# Seam: script argv (+ stdin) -> stdout, stderr, exit code and the bytes of the files it was given.
# Every fake secret below is built from parts at run time, so this file holds no whole token (push protection,
# the export leak check), and each is plainly fake (FAKE, EXAMPLE, 0000).
set -u

root=$(cd "$(dirname "$0")/.." && pwd)
S=${SECRET_SCAN:-$root/plugins/ordo/skills/projectrun/secret_scan.py}
tmp_root=${TMPDIR:-/tmp}
tmp_root=${tmp_root%/}
work=$(mktemp -d "$tmp_root/secret-scan-test.XXXXXX")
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

# run <args...>: sets rc, out, err (stdin from /dev/null unless the caller redirects)
run() { python3 -I "$S" "$@" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }
runin() { local f=$1; shift; python3 -I "$S" "$@" <"$f" >"$work/out" 2>"$work/err"; rc=$?; out=$(cat "$work/out"); err=$(cat "$work/err"); }

# ---------------------------------------------------------------- fake secrets, built from parts
x36=FAKE0FAKE0FAKE0FAKE0FAKE0FAKE0FAKE0X       # 36 chars
gh_tok="ghp""_$x36"
gh_pat="github""_pat_11FAKE0000_FAKEFAKEFAKEFAKEFAKE0000"
ant_key="sk-""ant-api03-FAKEFAKEFAKEFAKEFAKE-EXAMPLE0000"
aws_key="AKIA""FAKE0EXAMPLE0000"               # AKIA + 16
slack_tok="xox""b-0000000000-FAKEFAKEFAKE"
bearer_tok="FAKE""eyJhbGciOiJFAKE.EXAMPLE0000"
env_val="FAKE""s3cretEXAMPLE0000"
dotted_val="FAKE""s3cret.EXAMPLE0000"          # a dotted value, quoted in its cases (a string, not a name)
key_begin="-----BEGIN ""OPENSSH PRIVATE KEY-----"
key_end="-----END ""OPENSSH PRIVATE KEY-----"
key_body="FAKEKEYBODYFAKEKEYBODY0000"
oa_proj="sk-""proj-FAKE0FAKE0FAKE0FAKE0EXAMPLE0000"
oa_legacy="sk-""FAKE0FAKE0FAKE0FAKE0FAKE0EXAMPLE00000000000000"
stripe_sk="sk_""live_FAKE0FAKE0FAKE0EXAMPLE00"
stripe_rk="rk_""live_FAKE0FAKE0FAKE0EXAMPLE00"
google_key="AIza""FAKE0FAKE0FAKE0FAKE0EXAMPLE00000000"   # AIza + 35
gl_tok="glpat""-FAKE0FAKE0EXAMPLE0000"
url_pw="FAKE""pass0000"
jwt="eyJ""FAKEFAKEFAKE.eyJ""FAKEFAKEFAKE.FAKESIGNATURE0"

# fixture <name> <text>: one file per case, the secret on line 2
fixture() { printf 'first line, nothing here\n%s\nlast line\n' "$2" > "$work/$1.txt"; }
# each case: name|class reported|line 2|line 2 after redact (private-key is multi-line, set apart)
cases="github-token|github-token|token is $gh_tok in the text|token is <REDACTED> in the text
github-pat|github-token|pat $gh_pat end|pat <REDACTED> end
anthropic-key|anthropic-key|key $ant_key|key <REDACTED>
aws-access-key|aws-access-key|id $aws_key here|id <REDACTED> here
slack-token|slack-token|slack $slack_tok|slack <REDACTED>
bearer-token|bearer-token|Authorization: Bearer $bearer_tok|Authorization: Bearer <REDACTED>
openai-proj|openai-key|client key $oa_proj here|client key <REDACTED> here
openai-legacy|openai-key|old $oa_legacy|old <REDACTED>
openai-call|openai-key|client = OpenAI(api_key=\"$oa_proj\")|client = OpenAI(api_key=\"<REDACTED>\")
stripe-sk|stripe-key|stripe $stripe_sk|stripe <REDACTED>
stripe-rk|stripe-key|restricted $stripe_rk.|restricted <REDACTED>.
google-api-key|google-api-key|maps $google_key|maps <REDACTED>
gitlab-token|gitlab-token|gitlab $gl_tok|gitlab <REDACTED>
url-password|url-password|db postgres://admin:$url_pw@db.example.invalid:5432/app|db postgres://admin:<REDACTED>@db.example.invalid:5432/app
jwt|jwt|cookie $jwt end|cookie <REDACTED> end
env-assignment|env-assignment|export API_KEY=$env_val|export API_KEY=<REDACTED>
env-bare|env-assignment|  password: '$env_val'|  password: '<REDACTED>'
json-line|env-assignment|  \"password\": \"$env_val\",|  \"password\": \"<REDACTED>\",
json-inline|inline-assignment|{\"api_key\": \"$env_val\", \"x\": 1}|{\"api_key\": \"<REDACTED>\", \"x\": 1}
kwarg|inline-assignment|connect(host, api_key=\"$env_val\")|connect(host, api_key=\"<REDACTED>\")
semicolon|inline-assignment|then cfg.password='$env_val'; done|then cfg.password='<REDACTED>'; done
env-inline|inline-assignment|ran tool --api-key=$env_val then stopped|ran tool --api-key=<REDACTED> then stopped
quoted-dotted|env-assignment|password = \"$dotted_val\"|password = \"<REDACTED>\"
dotted-call|inline-assignment|login(password=\"$dotted_val\")|login(password=\"<REDACTED>\")"
fixture private-key "$key_begin"$'\n'"$key_body"$'\n'"$key_end"
while IFS='|' read -r name _cls text _red; do fixture "$name" "$text"; done <<< "$cases"
names="private-key $(printf '%s\n' "$cases" | cut -d'|' -f1 | tr '\n' ' ')"
field() { # field <name> <n>: field n of the case line (private-key: class, -, <REDACTED>)
  if [ "$1" = private-key ]; then case $2 in 2) echo private-key;; 4) echo '<REDACTED>';; esac; return; fi
  printf '%s\n' "$cases" | awk -F'|' -v n="$1" -v f="$2" '$1==n {print $f}'
}

# ---------------------------------------------------------------- scan: each class found at file:line, never the secret
secrets="$key_body $dotted_val $gh_tok $gh_pat $ant_key $aws_key $slack_tok $bearer_tok $env_val $oa_proj $oa_legacy $stripe_sk $stripe_rk $google_key $gl_tok $url_pw $jwt"
for c in $names; do
  want=$(field "$c" 2)
  f="$work/$c.txt"
  run scan "$f"
  if [ "$rc" = 1 ] && [ "$out" = "$f:2: $want" ]; then ok "scan finds $c as '$want' at line 2, exit 1"
  else bad "scan $c (rc=$rc out=[$out] err=[$err])"; fi
  leak=
  for s in $secrets; do case "$out$err" in *"$s"*) leak=$s;; esac; done
  [ -z "$leak" ] && ok "scan $c prints no secret" || bad "scan $c printed a secret"
done

# ---------------------------------------------------------------- near misses: must not match
cat > "$work/near.txt" <<EOF
Bearer tokens are used here, see the docs.
TOKEN_COUNT=5
AUTH_MODE=oauth2
MAX_TOKENS=819200000
PASSWORD=
API_KEY=\$API_KEY
API_KEY=<REDACTED>
    password = os.environ["PASSWORD"]
token = compute_token(user)
call(max_tokens=819200000, token=user_token)
the keyword=short here
AKIA lowercase akia$(printf 'fake0example0000')
ghp_short
sk-ant-short
xoxb-
-----BEGIN PUBLIC KEY-----
the key insight: keep it simple
    token = self.token_value
api_key = settings.api_key_value
secret = generate_secret
# dotted names with a digit: code, not secrets (a code commit is scanned too, item 30 T3b)
    token = self.token_v2
api_key = settings.API_KEY_2
key = hashlib.sha256
    client(token=cfg.token2, region_key=aws.us_east_1)
author: someone_handle
author: someone@example.invalid
authority=ca-2024
authority: the_city_council
primary_key: user_id_column
sort_key=lambda_free_name
keyboard_layout: us_international
client = OpenAI(api_key=os.environ["OPENAI_API_KEY"])
use bearer authentication_header here
sk-learn-tutorial-for-beginners-guide
https://user@example.invalid/path and http://example.invalid:8080/x
eyJnotajwt.short
EOF
run scan "$work/near.txt"
[ "$rc" = 0 ] && [ -z "$out" ] && ok "near misses: no match, exit 0" || bad "near misses matched (rc=$rc out=[$out] err=[$err])"

# clean file and several files at once
printf 'nothing to see\n' > "$work/clean.txt"
run scan "$work/clean.txt"
[ "$rc" = 0 ] && [ -z "$out" ] && ok "clean file: exit 0, no output" || bad "clean file (rc=$rc out=[$out])"
run scan "$work/clean.txt" "$work/aws-access-key.txt" "$work/slack-token.txt"
[ "$rc" = 1 ] && [ "$out" = "$work/aws-access-key.txt:2: aws-access-key
$work/slack-token.txt:2: slack-token" ] && ok "several files: one line per match, exit 1" || bad "several files (rc=$rc out=[$out])"

# stdin
runin "$work/github-token.txt" scan
[ "$rc" = 1 ] && [ "$out" = "-:2: github-token" ] && ok "scan stdin: reported as -:2, exit 1" || bad "scan stdin (rc=$rc out=[$out] err=[$err])"
runin "$work/clean.txt" scan
[ "$rc" = 0 ] && [ -z "$out" ] && ok "scan clean stdin: exit 0" || bad "scan clean stdin (rc=$rc out=[$out])"

# ---------------------------------------------------------------- redact in place: exact expected bytes
for c in $names; do
  f="$work/$c.txt"; chmod 640 "$f"
  run redact "$f"
  expect=$(printf 'first line, nothing here\n%s\nlast line\n' "$(field "$c" 4)")
  if [ "$rc" = 0 ] && [ "$(cat "$f")" = "$expect" ] && [ -n "$out" ]; then ok "redact $c: only the secret replaced, exit 0"
  else bad "redact $c (rc=$rc out=[$out] err=[$err] file=[$(cat "$f")])"; fi
  run scan "$f"
  [ "$rc" = 0 ] && ok "redact $c: a second scan is clean" || bad "redact $c: rescan rc=$rc out=[$out]"
  m=$(python3 -c 'import os,stat,sys;print(oct(stat.S_IMODE(os.stat(sys.argv[1]).st_mode)))' "$f")
  [ "$m" = 0o640 ] && ok "redact $c: file mode kept" || bad "redact $c: mode $m"
done
cp "$work/near.txt" "$work/near.bak"
run redact "$work/near.txt"
[ "$rc" = 0 ] && cmp -s "$work/near.txt" "$work/near.bak" && ok "redact near misses: file unchanged" || bad "redact near misses changed the file (rc=$rc)"
[ -z "$(find "$work" -name '.secret-scan-*')" ] && ok "redact: no temp file left" || bad "redact: temp file left"

# redact stdin -> stdout
printf 'a\nexport DB_PASSWORD="%s"\nb\n' "$env_val" > "$work/in.txt"
runin "$work/in.txt" redact
[ "$rc" = 0 ] && [ "$out" = $'a\nexport DB_PASSWORD="<REDACTED>"\nb' ] && [ "$err" = "-:2: env-assignment" ] && ok "redact stdin: redacted text on stdout, report on stderr" || bad "redact stdin (rc=$rc out=[$out] err=[$err])"

# ---------------------------------------------------------------- a secret inside a decision excerpt
cat > "$work/D-4.md" <<EOF
# D-4 context

> Test output:
> curl -H "Authorization: Bearer $bearer_tok" https://example.invalid/api
> env: ANTHROPIC_API_KEY=$ant_key
> the reviewer said: keep the token list short
EOF
run scan "$work/D-4.md"
[ "$rc" = 1 ] && [ "$out" = "$work/D-4.md:4: bearer-token
$work/D-4.md:5: anthropic-key" ] && ok "excerpt: both secrets found with their lines" || bad "excerpt scan (rc=$rc out=[$out])"
run redact "$work/D-4.md"
expect='# D-4 context

> Test output:
> curl -H "Authorization: Bearer <REDACTED>" https://example.invalid/api
> env: ANTHROPIC_API_KEY=<REDACTED>
> the reviewer said: keep the token list short'
[ "$rc" = 0 ] && [ "$(cat "$work/D-4.md")" = "$expect" ] && ok "excerpt: redacted, the rest kept word for word" || bad "excerpt redact (rc=$rc file=[$(cat "$work/D-4.md")])"

# ---------------------------------------------------------------- long lines finish fast (bounded name length)
python3 -c 'import sys; sys.stdout.write("a_key" * 16000 + "\n" + "password" * 10000 + "=x\n")' > "$work/long.txt"
t0=$(python3 -c 'import time; print(time.time())')
run scan "$work/long.txt"
secs=$(python3 -c 'import sys,time; print("%.1f" % (time.time() - float(sys.argv[1])))' "$t0")
[ "$rc" = 0 ] && python3 -c 'import sys; sys.exit(0 if float(sys.argv[1]) < 2 else 1)' "$secs" && ok "130 KB of name-like text: scanned in ${secs}s (< 2 s), no match" || bad "long lines: rc=$rc in ${secs}s"

# ---------------------------------------------------------------- fail closed: every failure is exit 2, never 0
closed() { # closed <label>: rc must be 2 and a one-line note, no traceback
  local lines; lines=$(printf '%s' "$err" | grep -c '')
  if [ "$rc" = 2 ] && [ "$lines" -ge 1 ] && ! printf '%s' "$err" | grep -q Traceback; then ok "fails closed: $1"
  else bad "fails closed: $1 (rc=$rc err=[$err])"; fi
}
run scan "$work/no-such-file"; closed "missing file"
mkdir "$work/adir"; run scan "$work/adir"; closed "a folder"
mkfifo "$work/fifo"; run scan "$work/fifo"; closed "a named pipe (not a regular file)"
ln -s "$work/clean.txt" "$work/link.txt"; run scan "$work/link.txt"; closed "a symlink"
run scan "$work/clean.txt" "$work/no-such-file"; closed "a missing file after a clean one"
run; closed "no mode"
run bogus "$work/clean.txt"; closed "unknown mode"
if [ "$(id -u)" != 0 ]; then
  printf 'x %s\n' "$aws_key" > "$work/locked.txt"; chmod 000 "$work/locked.txt"
  run scan "$work/locked.txt"; closed "unreadable file"
  run redact "$work/locked.txt"; closed "redact an unreadable file"
  chmod 600 "$work/locked.txt"
  mkdir "$work/ro"; printf 'x %s\n' "$aws_key" > "$work/ro/f.txt"; chmod 500 "$work/ro"
  run redact "$work/ro/f.txt"; closed "redact in a folder that cannot be written"
  chmod 700 "$work/ro"
  grep -qF "$aws_key" "$work/ro/f.txt" && [ "$(find "$work/ro" -mindepth 1 | wc -l | tr -d ' ')" = 1 ] && ok "failed redact: file and folder left as they were" || bad "failed redact changed the folder"
else
  ok "running as root: permission cases skipped"
fi
# a crash inside the scan (copy of the script with a raise planted in find) exits 2, not 0
sed 's/^    spans = \[\]$/    raise RuntimeError("planted")/' "$S" > "$work/crash.py"
if ! grep -q 'planted' "$work/crash.py"; then bad "crash copy: line to replace not found"
else
  python3 -I "$work/crash.py" scan "$work/clean.txt" >"$work/out" 2>"$work/err"; rc=$?; err=$(cat "$work/err"); closed "a crash in the scan"
  python3 -I "$work/crash.py" redact "$work/clean.txt" >"$work/out" 2>"$work/err"; rc=$?; err=$(cat "$work/err"); closed "a crash in redact"
fi

echo
echo "pass=$pass fail=$fail"
[ "$fail" -eq 0 ] || exit 1
