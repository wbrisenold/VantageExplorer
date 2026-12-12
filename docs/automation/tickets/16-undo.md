# 16 Undo the last file action

## What to build

- The panel keeps a journal of the last 20 file actions in memory while it is
  loaded: trash, move (drag or cut), rename and paste (copy or cut).
- `Ctrl+Z` steps back through the journal, newest first.
- Trash comes back through `model/trash.py`, which reads the freedesktop
  `.trashinfo` entry for the original path and moves the file back.
- A move or rename is undone with `mv` back; a copy paste is undone by removing
  the copies; a cut paste is undone by moving the files back.
- An undo that would overwrite a name stops before the first command and says
  why.
- The status line names what will come back: `Moved done · ^z undo move a.txt`.
- No key fires while a terminal tab is open or while an input is open.

## Acceptance criteria

- A too-short path, a missing trash entry and an occupied name each leave the
  files alone.
- Trashing a file and pressing undo puts it back with its content and removes
  the `.trashinfo`.
- Renaming and moving undo to the old name.
- Pasting a copy and pressing undo removes the copy.
- The footer shows the undo hint after an action.
- `./bin/tpl check` passes.
