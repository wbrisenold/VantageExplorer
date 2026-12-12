# 11 One terminal tab per folder

## What to build

A terminal session per tab: the terminal button adds a tab with its own shell
in the open folder, the strip shows one tab per session, and a second press in
the same folder selects the existing tab.

## Acceptance criteria

- Two folders give two terminal tabs, each in its own folder.
- `pwd` output stays in the session that ran it.
- Selecting a terminal tab shows that session's transcript.
- `./bin/tpl check` passes.

## Blocked by

- 10
