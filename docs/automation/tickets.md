# Ticket plan: Vantage Explorer

## 01 Working explorer panel

### What to build

The whole first-pass panel from `docs/automation/spec.md`:

- `manifest.json` (id `wbrisenold.vantageexplorer`, kind `panel`, `keepLoaded`).
- `Explorer.qml`: the entry `Item` with `opened`, `open(payloadJson)`,
  `close()`, a right-edge floating window with exclusive keyboard focus, and
  the theme surface from `Commons.Color`, `Style` and `Border`.
- `Listing.qml` and `Listing.js`: asynchronous directory listing with a
  `Process`, folders first, natural sort, hidden toggle, size and time.
- `Places.qml`: home, downloads, pictures, project folder, and mounts read from
  `/proc/self/mounts`, with `/run/media` marked as removable.
- `Tabs.qml`: tabs per folder with their own cursor and filter.
- `Preview.qml`: image, video poster through `ffmpegthumbnailer`, text head, and
  the fallback card.
- `Search.qml`: name filter and `rg` content search with the missing-`rg` note.
- `Actions.qml`: new folder, rename, copy, cut, paste, trash through
  `gio trash`, copy-then-remove moves, no silent overwrite.
- `OpenWith.qml`: `.desktop` candidates by MIME type, opened with `gio launch`.
- `ShellIpc` target for `state`, `open` and `close`.
- `README.md`, `LICENSE` and a short `AGENTS.md` pointer.

Verify on this machine: `omarchy plugin validate .` exits 0,
`omarchy-shell shell rescanPlugins` loads it without a QML error, and
`omarchy-shell shell toggle wbrisenold.vantageexplorer` opens and hides it.

### Acceptance criteria

- `omarchy plugin validate .` exits 0.
- `omarchy-shell shell toggle wbrisenold.vantageexplorer` opens the panel and a
  second call hides it; `omarchy-shell shell call wbrisenold.vantageexplorer
  state` answers `open` or `closed`.
- The shell log shows no QML error after the summon.
- A 500-entry folder lists in under 200 ms.
- A theme switch retints the open panel without a restart.
- Preview shows a JPEG, an MP4 poster and a text file.
- Copying 10 files reports progress and a result, and the files are there.
- `gio trash` on a test file moves it to the trash and the listing drops it.
- Content search finds a known string, and says `rg` is missing when it is.
- A drive mounted under `/run/media/<user>/<label>` appears under Places.
- `./bin/tpl check` passes.

### Blocked by

none

## 02 Panel settings and sort order

### What to build

A manifest `settings` block for the panel: width, default sort, hidden files,
and preview on or off, read from the shell settings UI. Sort order cycles by
key. The settings are read once on open and on `reloadConfig`.

### Acceptance criteria

- The four settings appear in the shell settings UI for the plugin.
- A width change applies on the next open.
- The sort key cycles and survives a reopen.

### Blocked by

01

## 03 Daily-use panel

### What to build

The second Grill round from `docs/automation/spec.md`: the bar icon and the
`bar-widget` kind; a 560 by 560 floating box with `exclusiveZone: 0` and
`OnDemand` keyboard focus; drag to move onto a folder or a place; pins saved to
`~/.local/share/vantageexplorer/pins.json`; a Recent view built by
`model/recent.py`; a terminal here and copy path; and a tidier surface.

### Acceptance criteria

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

### Blocked by

01

## 04 Remember the last folder

### What to build

Write the tab list and the active tab to
`~/.local/share/vantageexplorer/session.json` on close and on every tab change, read
it once before the first listing, and restore it. Check the restored folder
with `test -d`, and fall back to home when the file is missing, broken or
stale. A payload path still wins.

### Acceptance criteria

- Open a folder other than home, close the panel, restart the shell, open it:
  the same folder is listed.
- Two tabs, close, reopen: both tabs and the active tab are back.
- A saved folder that was deleted falls back to home.
- `{"path": "/tmp"}` still opens `/tmp`.
- `./bin/tpl check` passes.

### Blocked by

03

## 05 Persistent terminal, free space, deep name search

### What to build

`Ctrl+Alt+T` attaches the `vantageexplorer` tmux session, opening its window first
if it is not there. The footer shows the free space of the current folder from
`df`. `Ctrl+Shift+F` searches names four folders deep and lists the matches with
their relative paths.

### Acceptance criteria

- Closing the terminal window and pressing the key returns the same session.
- The footer shows free space that changes with the folder and disappears on
  Recent.
- A deep search finds a file four folders down and the row opens it.
- `./bin/tpl check` passes.

### Blocked by

04

## 06 The terminal tab

### What to build

A shell inside the panel that takes the place of the list and the preview, with
the prompt bar as its command line, a transcript with no escape codes, history
on `Up` and `Down`, `Ctrl+C` to interrupt and `Esc` to go back.

### Acceptance criteria

- A command typed in the bar shows its output in the panel.
- The shell starts in the open folder.
- Closing and reopening the tab keeps the same shell session.
- `./bin/tpl check` passes.

### Blocked by

05

## 07 Colour in the terminal tab

Follow-up from the round-6 review: the transcript strips colour, so errors and
directories do not stand out. See `docs/automation/tickets/07-colour-in-the-terminal-tab.md`.

### Blocked by

06

## 08 The terminal tab in the strip

### What to build

A tab strip with folder tabs, a terminal tab, a new-tab button and a close
button, where the terminal tab takes the whole body below the strip.

### Acceptance criteria

- The terminal covers the whole body below the strip, not a column beside the
  places rail.
- A folder tab returns to the files in that folder.
- `+` opens the current folder in a new tab.
- `./bin/tpl check` passes.

### Blocked by

- 07

## 09 Tab strip overflow

Follow-up from the round-7 review: many folder tabs push the terminal tab and
`+` out of the strip. See `docs/automation/tickets/09-tab-strip-overflow.md`.

### Blocked by

- 08

## 10 Terminal keys and safe file actions

### What to build

Narrow the terminal key guard to Return, point trash and copy at the row's own
path, and refuse to close the last tab.

### Acceptance criteria

- Return in the terminal tab keeps the terminal open.
- Ctrl+W and Ctrl+Tab still work in the terminal tab.
- Trash and copy on a Recent row use that row's full path.
- `./bin/tpl check` passes.

### Blocked by

- 08

## 11 One terminal tab per folder

### What to build

A terminal session per tab: the terminal button adds a tab with its own shell
in the open folder, the strip shows one tab per session, and a second press in
the same folder selects the existing tab.

### Acceptance criteria

- Two folders give two terminal tabs, each in its own folder.
- `pwd` output stays in the session that ran it.
- Selecting a terminal tab shows that session's transcript.
- `./bin/tpl check` passes.

### Blocked by

- 10
