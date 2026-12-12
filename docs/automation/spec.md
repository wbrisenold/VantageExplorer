# Spec: Vantage Explorer

A floating file explorer `panel` plugin for Omarchy, written in QML. Settled in
Grill: see `docs/automation/grill-summary.md` and
`docs/adr/0009-a-panel-plugin-inside-omarchy-shell-not-a-standalone-app.md`.

## Problem

An Omarchy user who works with files all day has three shapes available:
Folio/Nautilus, which ignores the theme; a fullscreen search overlay such as
`crmne.files`; or a separate app such as Omafiles or Flea. Neither shape keeps
a browsable folder beside the work. A developer wants the folder of last week's
AI project, and a photographer wants to move photos off a card into a project
folder, with a preview. Vantage Explorer adds the missing shape: a floating panel
that stays open, lists real directories and removable drives, previews files in
place, and does the file actions in the active theme.

## Objectives

1. One keyboard-first file browser as a shell plugin of kind `panel`.
2. Browse folders and removable drives; act on files in place.
3. Preview images, video posters and text inside the panel.
4. Find by name in the folder, and by content with `rg`.
5. Keep folders in tabs, with a places sidebar.
6. Follow the active theme through `Commons.Color` and `Style`, live.

## Stories

- As a developer, I press my hotkey, the panel opens at the folder I left, I
  type three letters, and Enter opens the project folder.
- As a developer, I keep `~/src` and `~/ai` in two tabs and move a model folder
  between them.
- As a photographer, I pick the camera card under Places, see each photo in the
  preview pane, select ten, and copy them into `~/Pictures/shoot-12`.
- As any user, I switch theme and the open panel retints without a restart.
- As any user, I delete a file and find it in the trash, not gone.

## Requirements

### Shape

- `manifest.json`: `schemaVersion: 1`, id `wbrisenold.vantageexplorer`, name
  `Vantage Explorer`, `kinds: ["panel"]`, `entryPoints: {"panel": "Explorer.qml"}`
  and `keepLoaded: true`. The id never starts with `omarchy.`.
- `Explorer.qml` is the panel entry. It is an `Item` with
  `property bool opened`, `function open(payloadJson)` and `function close()`,
  and it owns its own window, as `omarchy.osd` does.
- The window is a right-edge floating panel, 620 logical pixels wide, full
  height minus the gaps out. It takes exclusive keyboard focus while open and
  closes on `Escape`.
- `omarchy plugin validate .` passes.

### Browse

- Listing of one directory: folders first, then files, each sorted by name with
  a natural compare. Each row shows a type glyph, the name, the size and the
  modified time.
- Hidden entries are hidden by default, toggled by `.`.
- The listing runs in a `Process`, never on the UI thread, and a busy state
  shows while it loads.
- `Enter` opens the selected folder, or opens the selected file with the system
  handler. `Backspace` goes to the parent folder.
- `j`/`k`, `Down`/`Up`, `Home`/`End` move the cursor; the mouse gives the same
  actions and no more.

### Places and tabs

- Places: home, downloads, pictures, the Omarchy project folder if it exists,
  and every mounted filesystem from `/proc/self/mounts` that is not a system
  mount. A removable drive under `/run/media/<user>/<label>` is marked as such.
- `Tab` moves focus between Places, the listing and the preview. `Ctrl+T` opens
  the selected folder in a new tab, `Ctrl+W` closes the tab, `Ctrl+Tab` and
  `Ctrl+PageDown` switch tabs.
- Tabs keep their own folder, cursor and filter for the life of the shell
  process.

### Preview

- Images render with `Image` at panel width.
- Video shows a poster frame made by `ffmpegthumbnailer` into a temporary file
  when the binary exists.
- Text, code and markdown show the first 200 lines as plain text.
- Anything else shows a card with the name, size, MIME type and modified time.
- There is no preview work for a folder; it shows the entry count instead.

### Search

- `/` focuses a query field that filters the current folder by name as you type.
  `Enter` on the only match opens it; `Escape` clears the query.
- `Ctrl+F` switches to content search: `rg -l --no-messages -F -- <query>
  <folder>`, limited to 200 results and cancellable. The panel states when `rg`
  is missing (`which rg` fails) instead of failing silently.

### File actions

- `Ctrl+Shift+N` creates a folder, `F2` renames, `Ctrl+C` copies to a pending
  clipboard, `Ctrl+X` cuts, `Ctrl+V` pastes into the current folder, `Delete`
  moves to the trash with `gio trash`.
- A move across filesystems is a copy, then a remove of each source entry only
  after its copy exits 0. A failed copy removes the partial destination and
  leaves the source in place. No action ever overwrites without a confirm step.
- A running action shows its name and a result line; the listing refreshes when
  it ends.
- The panel writes only under the folder the user is in and the destination the
  user picks. It never writes under `$OMARCHY_PATH`.

### Open with

- `Ctrl+O` lists the `.desktop` entries under `/usr/share/applications` and
  `~/.local/share/applications` whose `MimeType` includes the file's MIME type
  from `file --mime-type -b`, and opens the chosen one with
  `gio launch <desktop-file> <path>`.

### Install and docs

- `README.md` gives the install command
  (`omarchy plugin add <repo> --enable --yes`), the toggle command
  (`omarchy-shell shell toggle wbrisenold.vantageexplorer`) and the exact Hyprland
  binding line to add by hand. The plugin never edits the user's bindings.
- The repository keeps `LICENSE` (MIT) and a short `AGENTS.md` pointer.

## Constraints

- Runs inside the long-lived `omarchy-shell` Quickshell process, unsandboxed,
  behind the third-party facade. A QML error can take down the bar, so files
  stay small and every `Process` has a bounded timeout.
- Omarchy Quattro 4.6, Qt 6.12: `import qs.Commons as Commons`, palette only
  through `Commons.Color`, metrics only through `Style`, borders through
  `Border`. No hard-coded colour anywhere.
- QML plus the tools the system already has: `find`, `file`, `rg`, `gio`,
  `ffmpegthumbnailer`, `xdg-open`. No new package, no daemon, no network.
- Existing tools stay untouched: Folio, `crmne.files`, Omafiles, Flea and the
  current `Super + Shift + F` binding.
- The quality gate is `./bin/tpl check`. Verification uses
  `omarchy-shell shell rescanPlugins` and a summon; a shell restart is not part
  of the flow.

## Acceptance criteria

1. `omarchy plugin validate .` exits 0 at the repository root.
2. `omarchy-shell shell toggle wbrisenold.vantageexplorer` shows the panel; a
   second call hides it; `omarchy-shell shell call wbrisenold.vantageexplorer
   state` answers `open` or `closed`.
3. The shell log has no QML error after the summon.
4. A folder with 500 entries lists in under 200 ms on this machine.
5. A theme switch retints the open panel without a restart.
6. Preview shows a JPEG, an MP4 poster and a text file.
7. Copy of 10 files into a new folder reports progress and a result.
8. `gio trash` on a test file puts it in the trash and the listing drops it.
9. Content search finds a known string in a test tree, and says `rg` is missing
   when it is absent.
10. A mounted drive under `/run/media` appears under Places and lists.
11. `./bin/tpl check` passes.

## Exclusions

- SFTP, SMB, WebDAV, cloud drives, archive browsing.
- Batch rename, compression, checksums, git status, AI actions.
- Replacing the default file manager, `xdg-open` wiring, file dialogs.
- Unmounting, formatting, mounting; drive management stays with `udisksctl`.
- Drag and drop out of the panel.
- macOS, Windows, a system package, an AUR recipe, a marketplace listing.

## Risks

- Unsandboxed code in the shell. Mitigation: small QML files, a bounded
  `Process` per action, and a load test through the shell before the review.
- Data loss in copy and move. Mitigation: copy first, remove the source only on
  exit 0, never overwrite without a confirm, and one test per path.
- A slow card or a hung mount freezes the panel. Mitigation: every listing and
  action is asynchronous, with a visible busy state and a timeout.
- The niche is crowded: `crmne.files` browses folders too. Mitigation: the
  panel shape and the live theme are the difference; if the panel shape is not
  better, stop and use the existing tool.
- A 560-pixel panel can be too narrow for a wide photo grid. Mitigation: the
  preview is a single item, not a grid, and the width is one setting.

## Change set 2: bar, drag, pins, recent

Settled in the second Grill round: `docs/automation/grill-summary.md`.

**Problem.** The first panel did not survive daily use. It opened full height
and asked Hyprland for 636 pixels on the right, so opening it squeezed every
tiled window. It took the keyboard whenever it was open, so typing in the
window behind did nothing. A user could not move a file with the pointer, keep
a working folder at hand, see what changed recently, or open a terminal where
they were looking.

**Objectives.** A folder icon on the bar; a 560 by 560 floating box that
reserves no space; the keyboard only after a click; drag to move; pins saved
across restarts; a Recent view; a terminal here and copy path; and a tidier
surface.

**Stories.** I press the bar icon and the panel appears over my editor, which
keeps its size and its keys. I drag `notes.md` onto the `Work` row and it moves.
I pin `~/Projects/folio-local` once and it is one click away later. I open
Recent and click the card folder I copied from an hour ago. `Ctrl+Shift+T`
opens a terminal in the folder on screen. `Ctrl+Shift+C` copies a path.

**Requirements.**

- `manifest.json` lists `panel` and `bar-widget`, with `entryPoints.barWidget`
  and `barWidget.defaultSection`.
- `BarWidget.qml` is one folder icon that calls
  `bar.shell.toggle("wbrisenold.vantageexplorer", "{}")` and owns no state.
- The window is a `PanelWindow` with `implicitWidth`, `implicitHeight`,
  anchored top and right, `exclusiveZone: 0`, and
  `WlrKeyboardFocus.OnDemand` while open.
- Drag uses an eight pixel threshold, a floating name chip, a highlighted
  target, and a `test -e` check before any `mv`.
- Pins are `{path, dir}` objects in `~/.local/share/vantageexplorer/pins.json`, read
  at start, written after every change, and shown first in Places with a star.
- Recent is a view, not a folder: rows carry `fullPath` and every action reads
  its path through one helper. `model/recent.py` reports
  `<mtime> <size> <d|f> <path>`, walks the home folder to depth three with a two
  second budget, and keeps the newest 80.
- Terminal uses `omarchy-launch-terminal --dir=<folder>`; copy path uses
  `wl-copy`.
- Every colour comes from `Commons.Color`, `Style` and `Util.alpha`.

**Constraints.** QML inside `omarchy-shell`, no daemon and no package.
Wayland does not let a layer-shell surface drag a file into another
application, so drag stays inside the panel. `python3` is the only new
runtime dependency. One window, one screen.

**Acceptance criteria.** `omarchy plugin validate .` exits 0 and
`./bin/tpl check` passes. `omarchy plugin list` shows `panel,bar-widget` as
enabled. With the panel open, the reserved area is `[0, 54, 0, 0]` and a tiled
window keeps its size. A dragged file lands; an existing name stops the move; a
folder cannot go into itself. A pinned file and folder both survive
`omarchy-restart-shell`. Recent lists 80 items in under a second and walks into
a folder. The footer shows `^p pin` without clipping.

**Exclusions.** Dragging a file out of the panel into another app; a settings
UI for the panel size or the Recent window; writing to the desktop's recent
list; Recent across machines or per tab.

**Risks.** A drag that starts on an ordinary click could fight double-click, so
the threshold and the release decide. A large home folder could slow Recent, so
the walk is bounded. `OnDemand` could make the panel hard to type into, so a
click gives it the keyboard. `mv` could overwrite, so the target is tested
first.

## Change set 3: remember the last folder

**Problem.** The panel opens at the home folder after every shell restart, so a
user who works in one project folder re-finds it every morning.

**Objectives.** Restore the tab list and the active tab from the last close,
across a shell restart. A payload path still wins. A folder that is gone falls
back to home.

**Requirements.**

- The session file is `~/.local/share/vantageexplorer/session.json` and holds
  `{ "tabs": ["/path", ...], "index": 0 }`.
- It is written on close and whenever the tab list changes.
- It is read once, before the first listing, and parsed defensively: a missing
  or broken file opens home.
- The restored folder is checked with `test -d`; a stale path falls back to
  home.
- A payload path (`{"path": ...}`) still opens that folder on top of the
  restored tabs.

**Acceptance criteria.** Open a folder other than home, close, restart the
shell, open: the same folder is listed. Two tabs, close, reopen: both tabs and
the active tab are back. A saved folder that was deleted: the panel opens at
home. A payload path still opens that folder.

**Exclusions.** Cursor position, filter text and scroll position are not
saved. Recent is a view and is not restored.

**Risks.** A stale path could show an empty panel, so the path is tested. A
truncated file could fail to parse, so a failure opens home.

## Change set 4: persistent terminal, free space, deep name search

**Problem.** A terminal closed by mistake loses its scrollback and its running
job, the free space of the drive is invisible, and a file two folders down
needs a content search or a manual walk.

**Objectives.** One terminal session that survives its window, the free space
of the folder's filesystem in the footer, and a name search that walks
subfolders.

**Requirements.**

- Persistent terminal: `tmux` session named `vantageexplorer`, opened with
  `omarchy-launch-or-focus vantageexplorer-terminal -- omarchy-launch-terminal
  --app-id=vantageexplorer-terminal --dir=<folder> tmux new -As vantageexplorer`. If
  `tmux` is missing, open a plain terminal in the folder instead.
- Free space: `df -h --output=avail <folder>`, shown in the footer next to the
  path, refreshed with every listing and cleared on the Recent view.
- Deep name search: `Ctrl+Shift+F`, `find -L <folder> -maxdepth 4 -mindepth 1
  -iname '*<text>*'`, rows carry `fullPath`, the name is relative to the
  folder, and a row opens like a Recent row.
- No colour outside `Commons.Color`, `Style` and `Util.alpha`.

**Acceptance criteria.** Closing the terminal window and pressing the key again
returns the same session with its history. The footer shows a free-space value
that changes with the folder, and nothing on Recent. A deep search for a known
name finds a file four folders down, and the row opens it.

**Exclusions.** No embedded terminal inside the panel, no tmux configuration,
no remote filesystem free space, no deep content search.

**Risks.** `tmux` may be missing, so the terminal falls back to a plain shell.
`df` may fail on a stale mount; the footer then shows nothing. A deep search on
a huge tree can take a moment; the search is bounded to depth four.

## Change set 5: the terminal tab

**Problem.** The terminal was a second window, not part of the panel.

**Objectives.** A shell inside the panel, in place of the list and the preview,
with the panel's prompt bar as its command line.

**Requirements.**

- The shell runs as `script -qfc "$SHELL -i" /dev/null`, so it has a pty.
- Output streams through a `StdioCollector` with `waitForEnd: false`; the
  transcript strips ANSI escapes, carriage returns and control bytes, and keeps
  its last 60 000 characters.
- `termRun` writes a line and records it in the history; `termHistoryStep`
  walks the history; `termInterrupt` writes `Ctrl+C`.
- The terminal pane replaces the list and the preview; `Esc` closes it and
  `openTerminalTab()` focuses the prompt bar.
- `Ctrl+Shift+T` still opens a terminal window; `mode: terminal` in the IPC
  payload opens the tab.
- No colour outside `Commons.Color`, `Style` and `Util.alpha`.

**Acceptance criteria.** A command typed in the bar shows its output in the
panel; the shell starts in the open folder; the session survives a tab close;
`./bin/tpl check` passes.

**Exclusions.** No full-screen app support inside the tab, no ANSI colour, no
tmux, no terminal scrollback beyond the cap.

**Risks.** A full-screen app draws noise until it exits; the README says so.
The collector keeps the whole buffer, so a very long session grows memory
slowly; the transcript itself is capped.

## Change set 6: the terminal tab in the strip

**Problem.** The terminal sat under the places rail as a section, and the tab
strip was a row of pills.

**Objectives.** One tab strip that holds the folder tabs and a terminal tab; the
terminal tab takes the whole body.

**Requirements.**

- The strip holds: the folder tabs, a `Terminal` tab, a `+` for a new tab.
- A tab is a rounded rectangle, filled with the accent tint when active, with a
  2px accent underline; a `×` closes it when more than one tab exists.
- `terminalMode` hides the body row, so the terminal pane fills the whole area
  below the strip.
- `selectTab` leaves the terminal when it returns to a folder, even for the tab
  that is already current.
- `closeTabAt(index)` closes a tab that is not the current one.
- No colour outside `Commons.Color`, `Style` and `Util.alpha`.

**Acceptance criteria.** The terminal covers the whole body below the strip.
A folder tab returns to the files. `./bin/tpl check` passes.

**Exclusions.** No tab reordering or dragging, no second shell session.

**Risks.** The hidden body row leaves the body with one visible child; if the
pane is not hidden with it, the space splits in two, which was seen once and
fixed.

## Research brief

The second round used `docs/automation/research-brief.md`, recorded 2026-12-12
with the pinned `last30days` 4.10.0 tool. The evidence put speed of the common
path and one place for recent work above feature count:

- <https://github.com/jordond/dfdu>
- <https://github.com/Termix-SSH/Plugin-File-Manager/issues/88>

## Domain references

- [Glossary](../../GLOSSARY.md)
- [ADR 0001: standalone template not a fork](../adr/0001-standalone-template-not-a-fork.md)
- [ADR 0002: home repo with child repos](../adr/0002-home-repo-with-child-repos.md)
- [ADR 0003: context mode as context engine](../adr/0003-context-mode-as-context-engine.md)
- [ADR 0004: public template full scaffold](../adr/0004-public-template-full-scaffold.md)
- [ADR 0005: research first grill and unblock chain](../adr/0005-research-first-grill-and-unblock-chain.md)
- [ADR 0006: pilot role selection](../adr/0006-pilot-role-selection.md)
- [ADR 0007: agency gate and roster source](../adr/0007-agency-gate-and-roster-source.md)
- [ADR 0008: harness detection and setup](../adr/0008-harness-detection-and-setup.md)
- [ADR 0009: a panel plugin inside omarchy shell not a standalone app](../adr/0009-a-panel-plugin-inside-omarchy-shell-not-a-standalone-app.md)
