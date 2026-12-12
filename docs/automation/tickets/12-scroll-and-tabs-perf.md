# 12 Scroll and tab switch speed

## What to build

Make the list and the tab strip hold up with thousands of entries and many
open tabs, without burning CPU or GPU when the panel sits idle.

- Cache each entry's sort key and sort once per listing and sort mode, not per
  filter keystroke.
- Keep each tab's rows so a switch paints before the new listing arrives.
- Skip the rebuild when a listing comes back identical.
- Debounce the preview process, the filter, and session writes.
- Anchored row texts with `reuseItems` and a small `cacheBuffer` instead of a
  layout per row.
- Cap the painted rows at 2000 with a footer note.
- Scroll the tab strip sideways and keep `+` pinned.

## Acceptance criteria

- 3000 entries sort in the harness and a repeat rebuild reuses the sort.
- Cursor moves do not spawn a preview process each.
- A tab switch shows its cached rows immediately.
- Idle CPU with a 3000-entry folder open stays near the shell's baseline.
- `./bin/tpl check` passes.
