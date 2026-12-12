# 04 Remember the last folder

## What to build

Write the tab list and the active tab to
`~/.local/share/vantageexplorer/session.json` on close and on every tab change, read
it once before the first listing, and restore it. Check the restored folder
with `test -d`, and fall back to home when the file is missing, broken or
stale. A payload path still wins.

## Acceptance criteria

- Open a folder other than home, close the panel, restart the shell, open it:
  the same folder is listed.
- Two tabs, close, reopen: both tabs and the active tab are back.
- A saved folder that was deleted falls back to home.
- `{"path": "/tmp"}` still opens `/tmp`.
- `./bin/tpl check` passes.

## Blocked by

- 03
