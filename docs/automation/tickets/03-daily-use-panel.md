# 03 Daily-use panel

## What to build

The second Grill round from `docs/automation/spec.md`: the bar icon and the
`bar-widget` kind; a 560 by 560 floating box with `exclusiveZone: 0` and
`OnDemand` keyboard focus; drag to move onto a folder or a place; pins saved to
`~/.local/share/vantageexplorer/pins.json`; a Recent view built by
`model/recent.py`; a terminal here and copy path; and a tidier surface.

## Acceptance criteria

- `omarchy plugin validate .` exits 0 and `./bin/tpl check` passes.
- `omarchy plugin list` shows `panel,bar-widget` as enabled, and the folder
  icon sits on the bar.
- With the panel open, the monitor reserves `[0, 54, 0, 0]` on the right, and
  the tiled window keeps its size.
- A dragged file lands in the target folder; an existing name stops the move;
  a folder cannot be dropped into itself.
- A pinned file and a pinned folder show at the top of Places with a star and
  survive `omarchy-restart-shell`.
- Recent lists 80 items, `Recent` leads Places, and a folder row walks into it.
- The footer shows `^p pin` without clipping.

## Blocked by

- 01
