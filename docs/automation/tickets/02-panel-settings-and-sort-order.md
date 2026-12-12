# 02 Panel settings and sort order

## What to build

A manifest `settings` block for the panel: width, default sort, hidden files,
and preview on or off, read from the shell settings UI. Sort order cycles by
key. The settings are read once on open and on `reloadConfig`.

## Acceptance criteria

- The four settings appear in the shell settings UI for the plugin.
- A width change applies on the next open.
- The sort key cycles and survives a reopen.

## Blocked by

- 01
