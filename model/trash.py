#!/usr/bin/env python3
"""Find a trashed file by its original path and put it back.

Usage: trash.py restore <original path>

Exit codes: 0 restored, 1 not found in any trash, 2 the original path is
occupied again, 3 the trash entry is broken.
"""

import os
import sys
import shutil


def info_dirs(target):
    home = os.path.expanduser("~")
    data = os.environ.get("XDG_DATA_HOME") or os.path.join(home, ".local", "share")
    yield os.path.join(data, "Trash", "info")
    # A file on another filesystem is trashed on that filesystem.
    mounts = []
    try:
        with open("/proc/self/mounts", "r", errors="replace") as f:
            for line in f:
                parts = line.split()
                if len(parts) < 2:
                    continue
                mount = parts[1].replace("\\040", " ")
                if target.startswith(mount.rstrip("/") + "/"):
                    mounts.append(mount)
    except OSError:
        return
    for mount in sorted(mounts, key=len, reverse=True):
        yield os.path.join(mount, ".Trash-%d" % os.getuid(), "info")


def original_path(info_file):
    try:
        with open(info_file, "r", errors="replace") as f:
            for line in f:
                if line.startswith("Path="):
                    return line[5:].strip()
    except OSError:
        return None
    return None


def restore(target):
    for info_dir in info_dirs(target):
        if not os.path.isdir(info_dir):
            continue
        files_dir = os.path.join(os.path.dirname(info_dir), "files")
        for name in sorted(os.listdir(info_dir)):
            if not name.endswith(".trashinfo"):
                continue
            info_file = os.path.join(info_dir, name)
            if original_path(info_file) != target:
                continue
            item = os.path.join(files_dir, name[: -len(".trashinfo")])
            if not os.path.exists(item):
                return 3
            if os.path.lexists(target):
                return 2
            parent = os.path.dirname(target)
            if parent and not os.path.isdir(parent):
                os.makedirs(parent, exist_ok=True)
            shutil.move(item, target)
            try:
                os.remove(info_file)
            except OSError:
                pass
            return 0
    return 1


def main(argv):
    if len(argv) < 3 or argv[1] != "restore":
        sys.stderr.write("usage: trash.py restore <path>\n")
        return 64
    return restore(argv[2])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
