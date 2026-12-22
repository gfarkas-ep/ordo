#!/usr/bin/env python3
"""Secret scan (ordo plugin, /ordo:projectrun): find or redact secrets in files or stdin with a fixed pattern list.

    python3 -I secret_scan.py scan [FILE...]     no FILE: read stdin
    python3 -I secret_scan.py redact [FILE...]   no FILE: read stdin, write the redacted text to stdout

scan prints one line per match, `<path>:<line>: <class>` (`-` for stdin), never the matched text.
redact replaces each match with <REDACTED> (for an assignment, a URL password or a bearer token only the value) and prints the same
lines for what it replaced (on stderr when the text goes to stdout). A file is rewritten whole: temp file in the
same folder, then an atomic rename; its mode is kept. A file with no match is not touched.

Pattern classes: private-key (a PEM private key block; an unterminated block is matched to the end), github-token,
anthropic-key, openai-key (sk-proj-, sk-svcacct-, sk-admin-, legacy sk-), stripe-key (sk_/rk_ live or test),
google-api-key (AIza), gitlab-token (glpat-), aws-access-key, slack-token (tokens and webhook URLs), jwt,
url-password (the password in scheme://user:<password>@host), bearer-token (holding a digit), env-assignment (a whole line
`[export ]NAME=value`, `NAME: value` or `"name": "value",`) and inline-assignment (inside a line `NAME=value`, such
as `--api-key=value` or `api_key="value")`, or `"name": "value"`). NAME holds key, secret, token, password, passwd,
pwd, credential, or auth as a word part (not author); the value has 8 or more characters, a letter and a digit or a
symbol other than _ . -, so a bare or dotted name (self.token_value), a $reference, a <placeholder> or a call is
not taken; an unquoted dotted name is not taken even with a digit (self.token_v2, hashlib.sha256), since code is
scanned too. When two matches overlap, the one starting first (or earlier in the list) names the class.

Exit codes: 0 scan found nothing, or redact wrote every file; 1 scan found a match; 2 failure: bad usage, a file
that is missing, unreadable, not a regular file or a symlink, a write that failed, or any crash. A failure is never
a pass: treat every non-zero exit as "not clean". Files are read as bytes, so any encoding is scanned.

Standard library only; no network, no spawned processes.
"""
import os
import re
import stat
import sys
import tempfile

# assignments: a NAME that holds a secret word (auth only as a whole word part: auth, _auth, auth_, never author),
# both sides bounded so a long run of name characters cannot make the scan slow
NAME = rb"[A-Za-z0-9_.-]{0,64}(?:key|secret|token|passw(?:or)?d|pwd|credential|(?<![a-z])auth(?![a-z]))[A-Za-z0-9_.-]{0,64}"
V = rb"[^\s\"'`#<$(){}\[\],;]"
# a value: 8+ characters, a letter, and a digit or a symbol other than _ . - (so a bare or dotted name is no secret)
# an unquoted dotted name (self.token_v2, settings.API_KEY_2, hashlib.sha256) is code, even with a digit
DOTTED = rb"(?:(?<=[\"'])|(?![A-Za-z_][A-Za-z0-9_]{0,128}(?:\.[A-Za-z_][A-Za-z0-9_]{0,128}){1,16}(?!" + V + rb")))"
VALUE = rb"(?P<secret>" + DOTTED + rb"(?=" + V + rb"{0,512}[A-Za-z])(?=" + V + rb"{0,512}[0-9!%&*+/=?@^|~\\])" + V + rb"{8,})"
PATTERNS = (  # earlier entries win when two matches start at the same place
    ("private-key", re.compile(
        rb"-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----[\s\S]*?(?:-----END [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----|\Z)")),
    ("github-token", re.compile(rb"\b(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,})")),
    ("anthropic-key", re.compile(rb"\bsk-ant-[A-Za-z0-9_-]{20,}")),
    ("openai-key", re.compile(rb"\bsk-(?:proj-|svcacct-|admin-)?(?=[A-Za-z0-9_-]{0,256}[0-9])[A-Za-z0-9_-]{20,}")),
    ("stripe-key", re.compile(rb"\b[rs]k_(?:live|test)_[A-Za-z0-9]{16,}")),
    ("google-api-key", re.compile(rb"\bAIza[0-9A-Za-z_-]{35}(?![0-9A-Za-z_-])")),
    ("gitlab-token", re.compile(rb"\bglpat-[A-Za-z0-9_-]{20,}")),
    ("aws-access-key", re.compile(rb"\b(?:AKIA|ASIA)[0-9A-Z]{16}\b")),
    ("slack-token", re.compile(
        rb"\bxox[abposr]-[A-Za-z0-9-]{10,}|https://hooks\.slack\.com/services/[A-Za-z0-9/_-]{20,}")),
    ("jwt", re.compile(rb"\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}")),
    ("url-password", re.compile(rb"\b[A-Za-z][A-Za-z0-9+.-]{0,20}://[^\s/:@]{1,256}:(?P<secret>[^\s/@<>]{1,256})@")),
    ("bearer-token", re.compile(rb"(?i)\bbearer[ \t]+(?P<secret>(?=[A-Za-z0-9._~+/-]{0,512}[0-9])[A-Za-z0-9._~+/-]{16,}=*)")),
    ("env-assignment", re.compile(  # a whole line: .env, YAML, a JSON line
        rb"(?im)^[ \t]*(?:export[ \t]+)?(?P<nq>[\"']?)" + NAME + rb"(?P=nq)[ \t]*[=:][ \t]*(?P<q>[\"']?)" + VALUE
        + rb"(?P=q)[ \t]*[,;]?[ \t]*(?:#.*)?$")),
    ("inline-assignment", re.compile(  # inside a line: NAME=value (a flag, a keyword argument) or "name": value
        rb"(?im)(?<![A-Za-z0-9_.-])(?:" + NAME + rb"[ \t]*=|(?P<nq>[\"'])" + NAME + rb"(?P=nq)[ \t]*[:=])[ \t]*(?P<q>[\"']?)"
        + VALUE + rb"(?P=q)(?=[\s),;\]}]|$)")),
)
ORDER = {name: i for i, (name, _rx) in enumerate(PATTERNS)}
MARK = b"<REDACTED>"


class Failure(Exception):
    pass


def find(data):
    """Sorted, non-overlapping (start, end, class) spans to redact in data (bytes)."""
    spans = []
    for name, rx in PATTERNS:
        for m in rx.finditer(data):
            if "secret" in rx.groupindex:
                spans.append((m.start("secret"), m.end("secret"), name))
            else:
                spans.append((m.start(), m.end(), name))
    spans.sort(key=lambda sp: (sp[0], ORDER[sp[2]]))
    merged = []
    for s, e, name in spans:
        if merged and s < merged[-1][1]:
            ps, pe, pname = merged[-1]
            merged[-1] = (ps, max(pe, e), pname)
        else:
            merged.append((s, e, name))
    return merged


def report(label, data, spans):
    return ["%s:%d: %s" % (label, data.count(b"\n", 0, s) + 1, name) for s, _e, name in spans]


def redact(data, spans):
    out, pos = [], 0
    for s, e, _name in spans:
        out += [data[pos:s], MARK]
        pos = e
    out.append(data[pos:])
    return b"".join(out)


def read_file(path):
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError as e:
        raise Failure("%s: cannot open (%s)" % (path, e.strerror or type(e).__name__))
    with os.fdopen(fd, "rb") as f:
        st = os.fstat(f.fileno())
        if not stat.S_ISREG(st.st_mode):
            raise Failure("%s: not a regular file" % path)
        try:
            return f.read(), st.st_mode
        except OSError as e:
            raise Failure("%s: cannot read (%s)" % (path, e.strerror or type(e).__name__))


def write_file(path, data, mode):
    d = os.path.dirname(os.path.abspath(path))
    try:
        fd, tmp = tempfile.mkstemp(prefix=".secret-scan-", suffix=".tmp", dir=d)
    except OSError as e:
        raise Failure("%s: cannot write (%s)" % (path, e.strerror or type(e).__name__))
    try:
        with os.fdopen(fd, "wb") as f:
            os.fchmod(f.fileno(), stat.S_IMODE(mode))
            f.write(data)
        os.replace(tmp, path)
    except BaseException as e:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise Failure("%s: cannot write (%s)" % (path, getattr(e, "strerror", None) or type(e).__name__))


def main(argv):
    if len(argv) < 2 or argv[1] not in ("scan", "redact"):
        print("secret_scan: usage: secret_scan.py scan|redact [FILE...]", file=sys.stderr)
        return 2
    mode, paths = argv[1], argv[2:]
    found = False
    if not paths:
        data = sys.stdin.buffer.read()
        spans = find(data)
        found = bool(spans)
        lines = report("-", data, spans)
        if mode == "scan":
            for line in lines:
                print(line)
        else:
            sys.stdout.buffer.write(redact(data, spans))
            sys.stdout.flush()
            for line in lines:
                print(line, file=sys.stderr)
        return 1 if found and mode == "scan" else 0
    for path in paths:
        data, fmode = read_file(path)
        spans = find(data)
        if not spans:
            continue
        found = True
        if mode == "redact":
            write_file(path, redact(data, spans), fmode)
        print("\n".join(report(path, data, spans)))
    return 1 if found and mode == "scan" else 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except Failure as e:
        print("secret_scan: failed, %s" % e, file=sys.stderr)
        sys.exit(2)
    except Exception as e:  # fail closed: a crash is never a clean result
        print("secret_scan: failed (%s)" % type(e).__name__, file=sys.stderr)
        sys.exit(2)
