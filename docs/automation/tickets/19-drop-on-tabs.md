# 19 Move folders between tabs

## What to build

- A tab is a drop target: the folder it shows is the folder the file moves to.
- Terminal tabs count too, and use the folder their session runs in.
- The tab under the drag is tinted and the hint reads `Move into tab <name>`.
- A multi-row drag moves every picked path into that tab's folder.
- The existing checks still apply: not into itself, not already here.
- The drop switches to the target tab, so the moved file is in view.

## Acceptance criteria

- Dragging a folder onto another tab moves it there and leaves the first tab
  empty.
- The hint and the tab tint show the target before the drop.
- Dropping the folder onto the tab it is already in says it is already there.
- `./bin/tpl check` passes.
