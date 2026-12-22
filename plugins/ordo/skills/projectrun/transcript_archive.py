#!/usr/bin/env python3
"""Transcript archive (ordo plugin, /ordo:projectrun): copy a run's transcripts into its run folder and fingerprint them.

    python3 -I transcript_archive.py archive <run-folder> <item> <transcript> [<helper-transcript> ...]
    python3 -I transcript_archive.py verify <run-folder>

Folder layout: run-folder.md beside this file. The run calls archive when it closes an item (the item's session and
helper transcripts) and at its end (its own session so far); no hook does.

archive copies each file, bytes only (never parsed), into <run-folder>/transcripts/<item>/ under its own name; a name
already there gets a numbered suffix (`agent-a1-1.jsonl`), nothing is overwritten. Then it appends one line per copied
file to <run-folder>/fingerprints.sha256 in `shasum -a 256` form (`<hex>  transcripts/<item>/<name>`), adding a
missing final newline first. The append holds an exclusive lock on that file, so a partial write of one call is never
interleaved with another's. Copy and hash are streamed, so a large file is never read whole. Each archived path is
printed on stdout once its line is written; when the append fails, the call's copies are removed.

Refused before anything is copied: a source that is a symlink, not a regular file, or not under ~/.claude/projects/
(HOME-relative); a bad item name; a run folder that is not a folder or whose own .gitignore is a symlink, not a
regular file, or does not ignore
/transcripts/ (a line `/transcripts/`, `/transcripts`, `transcripts/` or `transcripts`, trailing spaces allowed, with
no `!` line after it: fails closed); a transcripts/ or item folder that is a symlink.

verify rechecks every line of fingerprints.sha256 and prints one line per archived file that is missing (`missing:
<path>`) or changed (`changed: <path>`) and per malformed line (`bad line <n>`); when all match, one `ok:` line.

Exit codes: 0 done (verify: every file matches); 1 a copy failed (that file gets no fingerprint line and its partial
copy is removed; the other files are still archived), the fingerprint append failed (no copy of the call kept) or verify found a missing, changed or bad line;
2 refused or usage (nothing copied). Notes go to stderr, one line each.

Standard library only; no network, no spawned processes.
"""
import fcntl
import hashlib
import os
import re
import stat
import sys

sys.dont_write_bytecode = True

ITEM = re.compile(r"[a-z0-9][a-z0-9-]{0,63}", re.ASCII)
LINE = re.compile(r"([0-9a-f]{64}) [ *](transcripts/[a-z0-9][a-z0-9-]{0,63}/[^/]+)", re.ASCII)
IGNORE_FORMS = ("/transcripts/", "/transcripts", "transcripts/", "transcripts")
CHUNK = 1 << 20
FINGERPRINTS = "fingerprints.sha256"


class Refused(Exception):
    pass


def ignored(folder):
    """True when the run folder's own .gitignore ignores its transcripts/ folder. Fails closed: only trailing spaces
    are dropped (as git does), and any `!` line after the ignore line counts as not ignored."""
    try:  # git does not follow a symlinked .gitignore, so neither does this check
        fd = os.open(os.path.join(folder, ".gitignore"), os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError:
        return False
    try:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            return False
        with os.fdopen(os.dup(fd), encoding="utf-8", newline="") as f:
            text = f.read()
    except (OSError, UnicodeDecodeError):
        return False
    finally:
        os.close(fd)
    state = False
    for line in text.split("\n"):
        line = line.rstrip(" ")
        if line in IGNORE_FORMS:
            state = True
        elif line.startswith("!") and state:
            return False
    return state


def check_source(path, projects):
    """Refused unless path is a regular file, not a symlink, under the projects folder."""
    try:
        st = os.lstat(path)
    except OSError as e:
        raise Refused("cannot stat a source (%s): %s" % (type(e).__name__, path))
    if stat.S_ISLNK(st.st_mode):
        raise Refused("a source is a symlink: %s" % path)
    if not stat.S_ISREG(st.st_mode):
        raise Refused("a source is not a regular file: %s" % path)
    real = os.path.realpath(path)
    if os.path.commonpath([real, projects]) != projects:
        raise Refused("a source is not under ~/.claude/projects/: %s" % path)
    name = os.path.basename(real)
    if "\n" in name or "\\" in name:
        raise Refused("a source name holds a newline or backslash: %r" % name)


def reserve(item_dir, name):
    """Create a new empty file for name in item_dir, with a numbered suffix on a clash; (fd, name)."""
    stem, ext = os.path.splitext(name)
    k = 0
    while True:
        candidate = name if k == 0 else "%s-%d%s" % (stem, k, ext)
        try:
            fd = os.open(os.path.join(item_dir, candidate), os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
            return fd, candidate
        except FileExistsError:
            k += 1


def copy_one(src, item_dir):
    """Stream src into a new file in item_dir; (name, sha256 hex). OSError on failure, with no file left behind."""
    sfd = os.open(src, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)  # a FIFO swapped in after the check never blocks
    try:
        if not stat.S_ISREG(os.fstat(sfd).st_mode):
            raise OSError("not a regular file")
        dfd, name = reserve(item_dir, os.path.basename(src))
        dst = os.path.join(item_dir, name)
        try:
            h = hashlib.sha256()
            while True:
                chunk = os.read(sfd, CHUNK)
                if not chunk:
                    break
                h.update(chunk)
                view = memoryview(chunk)
                while view:
                    view = view[os.write(dfd, view):]
            os.fsync(dfd)
        except BaseException:
            os.close(dfd)
            try:
                os.unlink(dst)
            except OSError:
                pass
            raise
        os.close(dfd)
        return name, h.hexdigest()
    finally:
        os.close(sfd)


def append_lines(folder, lines):
    """Append the lines to fingerprints.sha256, under an exclusive lock on that file so a partial write of one call is
    never interleaved with another's; a missing final newline is added first."""
    fd = os.open(os.path.join(folder, FINGERPRINTS), os.O_RDWR | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o644)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        size = os.fstat(fd).st_size
        lead = "\n" if size and os.pread(fd, 1, size - 1) != b"\n" else ""
        data = (lead + "".join(lines)).encode("utf-8")
        view = memoryview(data)
        while view:
            view = view[os.write(fd, view):]
        os.fsync(fd)
    finally:
        os.close(fd)


def archive(folder, item, sources):
    if not ITEM.fullmatch(item):
        raise Refused("bad item name (lower case, digits, hyphens, at most 64)")
    if os.path.islink(folder) or not os.path.isdir(folder):
        raise Refused("the run folder is not a folder")
    if not ignored(folder):
        raise Refused("the run folder's .gitignore does not ignore /transcripts/")
    projects = os.path.realpath(os.path.join(os.path.expanduser("~"), ".claude", "projects"))
    for src in sources:
        check_source(src, projects)
    tdir = os.path.join(folder, "transcripts")
    item_dir = os.path.join(tdir, item)
    for d in (tdir, item_dir):
        if os.path.islink(d):
            raise Refused("%s is a symlink" % os.path.relpath(d, folder))
    try:
        os.makedirs(item_dir, exist_ok=True)
    except OSError as e:
        print("transcript_archive: cannot create transcripts/%s (%s); nothing archived" % (item, type(e).__name__),
              file=sys.stderr)
        return 1
    rc, lines, rels = 0, [], []
    for src in sources:
        try:
            name, digest = copy_one(src, item_dir)
        except OSError as e:
            print("transcript_archive: copy failed (%s), no fingerprint: %s" % (type(e).__name__, src), file=sys.stderr)
            rc = 1
            continue
        rel = "transcripts/%s/%s" % (item, name)
        lines.append("%s  %s\n" % (digest, rel))
        rels.append(rel)
    if lines:
        try:
            append_lines(folder, lines)
        except OSError as e:
            for rel in rels:  # no copy stays without its fingerprint
                try:
                    os.unlink(os.path.join(folder, rel))
                except OSError:
                    pass
            print("transcript_archive: cannot write %s (%s); copies removed" % (FINGERPRINTS, type(e).__name__),
                  file=sys.stderr)
            return 1
    for rel in rels:
        print(rel)
    return rc


def file_hash(path):
    """The sha256 hex of a regular file (not followed through a symlink), streamed; None when it cannot be read."""
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError:
        return None
    try:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            return None
        h = hashlib.sha256()
        while True:
            chunk = os.read(fd, CHUNK)
            if not chunk:
                return h.hexdigest()
            h.update(chunk)
    except OSError:
        return None
    finally:
        os.close(fd)


def verify(folder):
    try:
        with open(os.path.join(folder, FINGERPRINTS), encoding="utf-8", newline="") as f:
            text = f.read()
    except (OSError, UnicodeDecodeError) as e:
        print("transcript_archive: cannot read %s (%s)" % (FINGERPRINTS, type(e).__name__), file=sys.stderr)
        return 1
    rc, count = 0, 0
    for k, line in enumerate(text.split("\n"), 1):
        if not line:
            continue
        m = LINE.fullmatch(line)
        if not m:
            print("bad line %d" % k)
            rc = 1
            continue
        digest, rel = m.groups()
        path = os.path.join(folder, rel)
        if not os.path.lexists(path):
            print("missing: %s" % rel)
            rc = 1
        elif file_hash(path) != digest:
            print("changed: %s" % rel)
            rc = 1
        count += 1
    if rc == 0:
        print("ok: %d archived files match their fingerprints" % count)
    return rc


def main(argv):
    if len(argv) == 3 and argv[1] == "verify":
        return verify(argv[2])
    if len(argv) >= 5 and argv[1] == "archive":
        try:
            return archive(argv[2], argv[3], argv[4:])
        except Refused as e:
            print("transcript_archive: refused, %s; nothing archived" % e, file=sys.stderr)
            return 2
    print("transcript_archive: usage: transcript_archive.py archive <run-folder> <item> <transcript> [<helper> ...]"
          " | verify <run-folder>", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
