#!/usr/bin/env python3
"""Estimate history (ordo plugin): append one JSON line per finished task to ~/.config/ordo/estimates.jsonl.

    python3 -I estimates.py append <difficulty> <tier> <est_rounds> <act_rounds> <est_seconds> <act_seconds>
                                   <est_tokens> <act_tokens> [<act_work_seconds>]

Positional values only, each checked: difficulty `normal` or `hard`; tier `1` or `2`; rounds, seconds and tokens
non-negative integers (at most 12 digits). The optional 9th value, act_work_seconds (working time: wall time minus
the time spent waiting for the user), is such an integer no greater than act_seconds, or the word `unknown`. Anything
else, or a count other than 8 or 9 values, is refused: one line on stderr naming the field (never the value), exit 2,
nothing written, so no text can enter the file. The line holds the fields difficulty, tier, est_rounds, act_rounds,
est_seconds, act_seconds, est_tokens, act_tokens, act_work_seconds (an integer or the string "unknown"; only when
the 9th value was given) and time (UTC, ISO, as the usage log's time). Older lines without act_work_seconds are kept.

The caller checks the `ordo usage_log` switch; this script checks nothing about switches.

Each append takes an exclusive lock on the folder (about 2 s), reads the file, drops complete lines older than 90 days
and rewrites the file whole (temp file in the same folder, then atomic rename) with the new line. Lines that are not valid
JSON, have no valid time or are dated in the future are kept as they are. KEEP_DAYS, is_old and lock are imported from
hooks/usage_log.py (the usage log's rule, one copy). The file ends mode 600
(the temp file is created so), the folder is created mode 700, and no symlink is followed.

Any failure (unwritable folder, unreadable file, a file that is not a regular file, a symlink) exits 0 with a one-line
note on stderr and never raises; the file is left as it was.

Standard library plus hooks/usage_log.py; no network, no spawned processes.
"""
import json
import os
import re
import stat
import sys
import tempfile
import time

sys.dont_write_bytecode = True  # importing usage_log must not write a .pyc

HOOKS = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "hooks")
INT = re.compile(r"[0-9]{1,12}", re.ASCII)
# (field, kind) in argument order; kind: a set of allowed words or INT
FIELDS = (("difficulty", {"normal", "hard"}), ("tier", {"1", "2"}),
          ("est_rounds", INT), ("act_rounds", INT), ("est_seconds", INT), ("act_seconds", INT),
          ("est_tokens", INT), ("act_tokens", INT))


class Refused(Exception):
    pass


def parse(args):
    """The record (without time) for the argument list after `append`, or Refused."""
    if len(args) not in (8, 9):
        raise Refused("expected 8 or 9 values")
    record = {}
    for (name, kind), value in zip(FIELDS, args[:8]):
        if isinstance(kind, set):
            if value not in kind:
                raise Refused("bad %s" % name)
            record[name] = int(value) if name == "tier" else value
        elif kind.fullmatch(value):  # fullmatch: a trailing newline does not pass
            record[name] = int(value)
        else:
            raise Refused("bad %s" % name)
    if len(args) == 9:
        work = args[8]
        if work == "unknown":
            record["act_work_seconds"] = work
        elif INT.fullmatch(work) and int(work) <= record["act_seconds"]:
            record["act_work_seconds"] = int(work)
        else:
            raise Refused("bad act_work_seconds")
    return record


def read_existing(path):
    """The file's bytes, b'' when it does not exist; OSError for a symlink, a non-regular file or an unreadable file."""
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return b""
    with os.fdopen(fd, "rb") as src:
        if not stat.S_ISREG(os.fstat(src.fileno()).st_mode):
            raise OSError("not a regular file")
        return src.read()


def append(record):
    sys.path.insert(0, HOOKS)
    from usage_log import KEEP_DAYS, is_old, lock  # the usage log's prune rule and lock, one copy (imported here so a failed import fails open)
    home = os.environ.get("HOME", "")
    if not home or not os.path.isabs(home):
        raise OSError("no usable HOME")
    d = os.path.join(home, ".config", "ordo")
    if os.path.islink(d):
        raise OSError("folder is a symlink")
    os.makedirs(d, mode=0o700, exist_ok=True)
    dirfd = os.open(d, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        if not lock(dirfd):
            raise OSError("folder is locked")
        path = os.path.join(d, "estimates.jsonl")
        data = read_existing(path)
        cutoff = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() - KEEP_DAYS * 86400))
        *complete, rest = data.split(b"\n")  # only \n ends a line; rest is the unterminated tail, kept whatever its time
        kept = [c + b"\n" for c in complete if not is_old(c, cutoff)]
        if rest:
            kept.append(rest + b"\n")
        record = dict(record, time=time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()))
        kept.append((json.dumps(record, separators=(",", ":")) + "\n").encode("ascii"))
        tmpfd, tmp = tempfile.mkstemp(prefix=".estimates-", suffix=".tmp", dir=d)  # created mode 600
        try:
            with os.fdopen(tmpfd, "wb") as dst:
                dst.write(b"".join(kept))
            os.replace(tmp, path)
        except BaseException:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
    finally:
        os.close(dirfd)


def main(argv):
    if len(argv) < 2 or argv[1] != "append":
        print("estimates: usage: estimates.py append <difficulty> <tier> <rounds est act> <seconds est act> <tokens est act> [<act_work_seconds>]", file=sys.stderr)
        return 2
    try:
        record = parse(argv[2:])
    except Refused as e:
        print("estimates: refused, %s; nothing written" % e, file=sys.stderr)
        return 2
    try:
        append(record)
    except BaseException as e:  # fail open: never stop the task
        print("estimates: not written (%s)" % type(e).__name__, file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
