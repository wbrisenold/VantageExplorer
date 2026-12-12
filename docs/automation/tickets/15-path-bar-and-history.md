# 15 Path bar and history

## What to build

- `Ctrl+L` turns the folder path in the footer into a text input with the
  current path selected.
- Return resolves `~`, `~/…`, an absolute path, or a name inside the current
  folder, tests that it is a folder, then opens it. A failed test leaves the
  panel where it was and reports the path.
- `Esc` leaves the bar and restores the plain path.
- `Alt+Left` and `Alt+Right` step back and forward along the visited folders.
- Each tab keeps its own trail, saved with the tab.
- A click on the path starts the same input.
- Hidden files (`.`) and terminal tabs are untouched: no path or history key
  fires while a terminal tab is open.

## Acceptance criteria

- A typed `~/Work` opens that folder and drops the forward branch.
- Back and forward walk the same folders in both directions.
- Back returns false and does nothing in a terminal tab, and `Ctrl+L` does not
  start the path input there.
- `.` still adds hidden rows while the path input is open.
- `./bin/tpl check` passes.
