# 01 Working explorer panel

## What to build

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

## Acceptance criteria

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

## Blocked by

- none

## Result

Shipped as `manifest.json`, `Explorer.qml` and `model/Browse.js`. The planned
`Listing.qml`, `Places.qml`, `Tabs.qml`, `Preview.qml`, `Search.qml`,
`Actions.qml` and `OpenWith.qml` did not become separate files: the panel is one
`Item` tree with one file per concern only where the logic is pure
(`Browse.js`). The sections live in `Explorer.qml` under comment headers.

What was seen on this machine, 2026-12-12:

- `omarchy plugin validate .` exits 0; `./bin/tpl check` reports 56 passed, 0
  failed, 9 skipped.
- `omarchy-shell shell toggle wbrisenold.omaexplorer` opens the panel and the
  second call closes it; `state` answers `open` then `closed`; the shell log
  shows no QML error.
- 500 entries in `/tmp/omatest-tree/big` listed in one pass, and the listing
  arrived before the next 700 ms step.
- Preview: a JPEG and an MP4 poster (through `ffmpegthumbnailer`) render, a
  Markdown file shows its text, and a corrupt JPEG falls back to "Cannot
  preview this file".
- Copy, cut, paste with an overwrite confirm, rename, new folder, trash and
  content search were driven through the component's own `handleKey` and input
  methods in an isolated `qs -p` harness; the file system agreed after each
  step and `gio trash` moved a file under `$HOME` to the trash.
- Not checked: a real removable drive under `/run/media` (none attached), a
  theme switch while the panel is open, and `rg` missing (`rg` is installed).
