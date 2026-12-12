# 10 Terminal keys and safe file actions

## What to build

Narrow the terminal key guard to Return, point trash and copy at the row's own
path, and refuse to close the last tab.

## Acceptance criteria

- Return in the terminal tab keeps the terminal open.
- Ctrl+W and Ctrl+Tab still work in the terminal tab.
- Trash and copy on a Recent row use that row's full path.
- `./bin/tpl check` passes.

## Blocked by

- 08
