#!/usr/bin/env python3
"""7-day usage capture (ordo plugin, /ordo:projectrun): saves the status line's rate_limits.seven_day figure.

    <status line JSON> | python3 -I usage_capture.py           capture, prints nothing
    <status line JSON> | python3 -I usage_capture.py --tee     capture, and copy stdin to stdout unchanged
    python3 -I usage_capture.py read [--max-age-minutes N]     print the stored percentage

Capture reads the status line JSON on stdin and, when rate_limits.seven_day holds used_percentage and resets_at
(finite, non-negative numbers, not booleans), writes ~/.config/ordo/rate-limits.json as one JSON object:
used_percentage, resets_at (as given) and captured_at (UTC, ISO, whole seconds). The write is atomic (temp file in
the same folder, then rename); the file is mode 600, a new folder mode 700; a symlinked folder or file is not
followed and nothing is written. Any other input (no rate_limits, five_hour only, malformed JSON) or any failure
writes nothing and keeps an earlier reading. Capture always exits 0 with nothing on stderr, so the status line
keeps working; --tee copies stdin to stdout first, byte for byte, so it can sit in front of the user's own status
line command (status-line.md). An unknown argument exits 2 with a note.

read prints the stored percentage and exits 0. It exits 1 with a one-line note when the file is missing, not a
regular file, a symlink, malformed, dated in the future, or at least N minutes old (default 30: a reading exactly N
minutes old is stale). A bad --max-age-minutes value exits 2. ORDO_USAGE_NOW (epoch seconds) replaces the clock
for tests.

Standard library only; no network, no spawned processes.
"""
import calendar
import json
import math
import os
import re
import stat
import sys
import tempfile
import time

NAME = "rate-limits.json"
DEFAULT_MAX_AGE = 30  # minutes
MINUTES = re.compile(r"[0-9]{1,6}", re.ASCII)


def number(value):
    """The value when it is a finite, non-negative JSON number (not a bool); ValueError otherwise."""
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or value < 0:
        raise ValueError("not a usable number")
    return value


def folder():
    """~/.config/ordo; OSError when HOME is unset or not an absolute path."""
    home = os.environ.get("HOME", "")
    if not os.path.isabs(home):
        raise OSError("no usable HOME")
    return os.path.join(home, ".config", "ordo")


def capture(data):
    """Write the seven_day figure from the status line JSON bytes; ValueError or OSError when nothing is written."""
    seven = json.loads(data)["rate_limits"]["seven_day"]
    record = {"used_percentage": number(seven["used_percentage"]), "resets_at": number(seven["resets_at"]),
              "captured_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())}
    d = folder()
    os.makedirs(d, mode=0o700, exist_ok=True)
    os.close(os.open(d, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW))  # fails when the folder is a symlink
    path = os.path.join(d, NAME)
    if os.path.islink(path):
        raise OSError("file is a symlink")
    tmpfd, tmp = tempfile.mkstemp(prefix=".rate-limits-", suffix=".tmp", dir=d)  # created mode 600
    try:
        with os.fdopen(tmpfd, "w") as dst:
            dst.write(json.dumps(record, separators=(",", ":")) + "\n")
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def read(max_age_minutes):
    """The stored percentage as text; ValueError or OSError when missing, malformed, from the future or stale."""
    # O_NONBLOCK: a FIFO in its place opens at once instead of waiting for a writer, and is then refused
    with os.fdopen(os.open(os.path.join(folder(), NAME), os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as src:
        if not stat.S_ISREG(os.fstat(src.fileno()).st_mode):
            raise OSError("not a regular file")
        record = json.loads(src.read())
    percentage = number(record["used_percentage"])
    now = int(os.environ.get("ORDO_USAGE_NOW") or time.time())  # ORDO_USAGE_NOW: test clock, epoch seconds
    age = now - calendar.timegm(time.strptime(record["captured_at"], "%Y-%m-%dT%H:%M:%SZ"))
    if age < 0 or age >= max_age_minutes * 60:  # at exactly the limit the reading is stale
        raise ValueError("stale")
    return json.dumps(percentage)


def main(argv):
    args = argv[1:]
    if args[:1] == ["read"]:
        opts = args[1:]
        if opts == []:
            max_age = DEFAULT_MAX_AGE
        elif len(opts) == 2 and opts[0] == "--max-age-minutes" and MINUTES.fullmatch(opts[1]) and int(opts[1]) > 0:
            max_age = int(opts[1])
        else:
            print("usage_capture: usage: usage_capture.py read [--max-age-minutes N] (N a positive whole number)", file=sys.stderr)
            return 2
        try:
            print(read(max_age))
        except Exception as e:
            print("usage_capture: no usable 7-day reading (%s)" % type(e).__name__, file=sys.stderr)
            return 1
        return 0
    if args not in ([], ["--tee"]):
        print("usage_capture: usage: usage_capture.py [--tee] < status-line-json | usage_capture.py read [--max-age-minutes N]", file=sys.stderr)
        return 2
    try:
        data = sys.stdin.buffer.read()
    except BaseException:  # never break the status line: no note, exit 0
        return 0
    if args:
        try:
            sys.stdout.buffer.write(data)  # pass through first: the user's status line keeps its input whatever happens next
            sys.stdout.buffer.flush()
        except OSError:  # the reader has gone (closed pipe): point fd 1 at /dev/null so the exit flush cannot fail
            try:
                devnull = os.open(os.devnull, os.O_WRONLY)
                os.dup2(devnull, sys.stdout.fileno())
                os.close(devnull)
            except OSError:
                pass
    try:
        capture(data)
    except BaseException:  # never break the status line: no note, exit 0
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
