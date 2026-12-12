# 17 Tab strip fits and scrolls

## What to build

- One tab width for every tab: it shrinks as tabs fill the strip, from 160 down
  to 72 logical pixels, so more tabs stay readable before any scrolling.
- When the tabs still do not fit, the strip scrolls sideways (wheel or drag)
  and clips at its edge.
- The terminal button and `+` are pinned outside the scrolling area, so an
  overflow never pushes them out.
- Selecting a tab scrolls it into view. The offset is arithmetic from the tab
  width, not a lookup of the delegate.
- The terminal button opens a terminal tab for the folder on screen.

## Acceptance criteria

- With 30 tabs the `+` and the terminal button stay at the right edge.
- Tab width falls to 72 and the strip scrolls.
- Selecting the last tab sets a scroll offset that shows it.
- `./bin/tpl check` passes.
