#!/usr/bin/env python3
"""Recent files and folders for Vantage Explorer.

Two sources, merged and sorted newest first:

* what the desktop says was opened, from GTK's recently-used.xbel, so files
  opened in any app show up;
* what changed under the home folder in the last week, walked to depth three
  with a short time budget so a big home folder cannot stall the panel.

One line per item: <mtime>\t<size>\t<d|f>\t<path>.
"""

import calendar
import os
import sys
import time
import urllib.parse
import xml.etree.ElementTree as ET

home = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~")
limit = 80
changed_seconds = 7 * 24 * 3600
walk_budget = 2.0
skip_names = {"node_modules", "venv", "target", "build", "dist", "Library", "Applications"}

found = {}


def add(path, when=None):
    if not path:
        return
    try:
        st = os.stat(path)
    except OSError:
        return
    stamp = when or st.st_mtime
    if path not in found or stamp > found[path][0]:
        found[path] = (stamp, st.st_size if not os.path.isdir(path) else 0)


def opened_recently():
    xbel = os.path.join(home, ".local/share/recently-used.xbel")
    try:
        tree = ET.parse(xbel)
    except Exception:
        return
    for node in tree.getroot().iter():
        href = node.get("href") or ""
        if not href.startswith("file://"):
            continue
        path = urllib.parse.unquote(href[7:])
        when = 0
        stamp = (node.get("modified") or "").split(".")[0]
        try:
            parsed = time.strptime(stamp.rstrip("Z"), "%Y-%m-%dT%H:%M:%S")
            when = calendar.timegm(parsed) if stamp.endswith("Z") else time.mktime(parsed)
        except Exception:
            when = 0
        add(path, when or None)


def changed_lately():
    start = time.time()
    for base, dirs, files in os.walk(home):
        if time.time() - start > walk_budget:
            return
        depth = base[len(home):].count(os.sep)
        dirs[:] = [d for d in dirs if not d.startswith(".") and d not in skip_names]
        if depth >= 3:
            dirs[:] = []
        for name in files + dirs:
            if name.startswith("."):
                continue
            path = os.path.join(base, name)
            try:
                stamp = os.stat(path).st_mtime
            except OSError:
                continue
            if time.time() - stamp <= changed_seconds:
                add(path)


opened_recently()
changed_lately()

for path, (stamp, size) in sorted(found.items(), key=lambda item: item[1][0], reverse=True)[:limit]:
    kind = "d" if os.path.isdir(path) else "f"
    if "\t" in path or "\n" in path:
        continue
    print("%d\t%d\t%s\t%s" % (int(stamp), size, kind, path))
