# 09 Tab strip overflow

## What to build

Keep the tab strip usable when many folders are open: let the tabs scroll
horizontally, or shrink them to a minimum and keep the `Terminal` tab and `+`
pinned at the end.

## Acceptance criteria

- Ten folder tabs still leave the `Terminal` tab and `+` reachable.
- The active tab stays visible when it is selected from the keyboard.
- `./bin/tpl check` passes.

## Blocked by

- 08
