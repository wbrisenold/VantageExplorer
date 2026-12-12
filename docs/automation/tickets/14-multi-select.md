# 14 Multi-select

## What to build

Pick several rows and act on them together.

- `Space` toggles the row under the cursor, tinted while picked.
- `Shift+↑` and `Shift+↓` add the range from the anchor row to the cursor.
- `Shift+click` extends to the clicked row.
- The header badge shows the picked count instead of the item count.
- Copy, cut, trash and drag use every picked path; with no picks they keep
  using the row under the cursor.
- A multi-file drop checks every target name first, so a clash does nothing.
- Picks clear on a folder change, a tab switch, a terminal tab, and `Esc`.
- `Space` never picks while a terminal tab is open.

## Acceptance criteria

- Three `Space` presses report `3 picked`, and the badge agrees.
- A range from the anchor adds every row up to the cursor.
- Cutting two picked files pastes both.
- Dragging two picked files moves both, and neither stays behind.
- The terminal tab leaves the pick count at zero.
- `./bin/tpl check` passes.
