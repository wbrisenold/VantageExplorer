# Ticket plan: OmaExplorer

## 01 Working explorer panel

### What to build

The whole first-pass panel from `docs/automation/spec.md`:

- `manifest.json` (id `wbrisenold.omaexplorer`, kind `panel`, `keepLoaded`).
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
`omarchy-shell shell toggle wbrisenold.omaexplorer` opens and hides it.

### Acceptance criteria

- `omarchy plugin validate .` exits 0.
- `omarchy-shell shell toggle wbrisenold.omaexplorer` opens the panel and a
  second call hides it; `omarchy-shell shell call wbrisenold.omaexplorer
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
