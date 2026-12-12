# 05 Persistent terminal, free space, deep name search

## What to build

`Ctrl+Alt+T` attaches the `vantageexplorer` tmux session, opening its window first
if it is not there. The footer shows the free space of the current folder from
`df`. `Ctrl+Shift+F` searches names four folders deep and lists the matches with
their relative paths.

## Acceptance criteria

- Closing the terminal window and pressing the key returns the same session.
- The footer shows free space that changes with the folder and disappears on
  Recent.
- A deep search finds a file four folders down and the row opens it.
- `./bin/tpl check` passes.

## Blocked by

- 04
