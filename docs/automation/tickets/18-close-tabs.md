# 18 Close tabs

## What to build

- Every folder tab and terminal tab shows its `×`, not only the active or
  hovered one, so a tab can be closed directly.
- A narrow tab hides its folder icon first, so the name and the `×` keep room.
- `Ctrl+W` closes the tab on screen.
- Closing the last folder tab returns the panel to the home folder in that
  same tab instead of refusing the close.
- The terminal tab's `×` still closes the session and its shell process.

## Acceptance criteria

- A non-active tab shows `×` and closes with a click.
- `Ctrl+W` reduces the tab count and picks a neighbour.
- With one tab left, closing it shows the home folder and keeps one tab.
- `./bin/tpl check` passes.
