# Vantage Explorer

A file explorer panel for the Omarchy desktop, designed after
[Flea](https://github.com/thisisgm/flea) (MIT): the same four views, a rail of
pinned items, places and devices, a path bar with breadcrumbs, Quick Look on
`Space`, colour tags, ranked search, LocalSend and Vim keys, all inside a
floating panel on your bar.

![Vantage Explorer in list view, with pinned items and places on the left](docs/screenshots/explorer.png)

It is a shell plugin of kind `panel`, with a `bar-widget` entry for its bar
icon: QML inside `omarchy-shell`, no daemon, no second binary, no package of
its own. The panel is a layer-shell surface, so it floats over tiled windows
and reserves no space: opening it never moves or resizes them.

- **Repository:** <https://github.com/wbrisenold/VantageExplorer>
- **Licence:** MIT. The engineering layer this repo carries is documented in
  [AGENTS.md](AGENTS.md).

## Features

- **One icon on the bar.** A folder icon toggles the panel. Place it with one
  command, move it like any other bar widget.
- **Flea's layout.** A path bar with back and forward arrows and breadcrumbs
  that you can click, a rail with Pinned, Places (Home, Downloads, Documents,
  Music, Pictures, Videos, Projects, Trash) and Devices (drives under
  `/run/media`), the listing, and a status bar that shows the item count and
  the free space.
- **Four views.** `Ctrl+1` list (name, size and modified time), `Ctrl+2`
  columns (the folder, the children of the selected folder, and a preview
  column with facts), `Ctrl+3` grid (thumbnails, four across), `Ctrl+4` dual
  pane (two folders side by side, `Tab` switches pane).
- **Quick Look.** `Space` opens a large preview of the selected file: images,
  video posters through `ffmpegthumbnailer`, text with a head read, and the
  MIME type for anything else. `Esc` or `Space` closes it.
- **Vim keys.** `j` `k` move, `h` goes up, `l` opens, `y` `x` `p` copy, cut and
  paste, `r` renames, `dd` trashes, `z` undoes, `T` then `1` to `7` tags.
- **Tags.** Seven theme-coloured tags, shown as a dot on the row and searchable
  with `tag:red`, `tag:blue` and so on in the filter or the name search. They
  save to `~/.local/share/vantageexplorer/tags.json`.
- **Search.** `f` or `Ctrl+F` searches names under the open folder and ranks
  prefix matches first. `Ctrl+G` searches inside files with `rg`. `/` filters
  the current listing as you type.
- **Path bar.** `:` or `Ctrl+L` turns the bottom bar into a path input: an
  absolute path, `~/…`, or a name inside this folder. A typo leaves you where
  you were and says why. `Alt+Left` and `Alt+Right` walk back and forward.
- **Tabs.** `t` opens the folder on screen in a new tab, `w` closes the tab,
  `1` to `9` switch tabs, `Ctrl+Tab` goes to the next one. `+` in the path bar
  does the same as `t`.
- **File actions.** New folder (`Ctrl+Shift+N`) and new file, rename (`r` or
  `F2`), copy, cut and paste (`y` `x` `p` or `Ctrl+C` `Ctrl+X` `Ctrl+V`),
  trash (`dd` or `Delete`), and `z` or `Ctrl+Z` to undo the last trash, move,
  rename or paste. Nothing is overwritten: a clash stops and says so.
- **Pick several rows.** `v` picks the row under the cursor and `Shift+↑` or
  `Shift+↓` widens the range. Copy, cut, trash and tags act on all of them.
  `Esc` clears the picks.
- **Drag to move.** Drag a row onto a folder row or a place in the rail, and
  the file moves there. An existing name stops the move.
- **Context menu.** `m` or a right click opens a menu: open, Quick Look, new
  folder, new file, rename, copy, cut, paste, copy path, pin, LocalSend, tag,
  trash, terminal tab here and terminal window here. Right click works on a
  row in every view, on a rail or pinned item, and on empty space. Right click
  again, or click outside, to close the menu. The empty space menu adds new
  folder, new file, paste, hidden files, sort and terminal.
- **Pins.** Pin any folder or file from the context menu. Pinned items show in
  a Pinned section at the top of the rail. Click a pin to open the folder or
  file; right click a pin for the same menu as a row. Pins save to
  `~/.local/share/vantageexplorer/pins.json` and come back after a restart. A
  pin follows a rename, move or cut-paste. A trash removes the pin, and undo
  puts it back.
- **LocalSend.** Send one or more files to a nearby device with the
  `localsend-cli` command. The picker scans the local network for four seconds
  and lists the devices that answer. It sends files only, not folders. If
  `localsend-cli` is missing, or the LocalSend app already holds the port, the
  picker says so. The result shows in the status line.
- **Key sheet.** `?` shows every key on one sheet.
- **A terminal tab.** `Ctrl+T` adds a tab with a real shell in the folder on
  screen: a pty, a full screen and colour, so `vim`, `htop` and an agent CLI
  run inside the panel. `TERM` and `COLORTERM` are set. Each terminal tab keeps
  its own shell while the plugin is loaded. `Ctrl+Alt+T` closes the terminal tab
  and `Ctrl+Q` closes the panel, even while the shell has the keys. If the Kwi
  module is missing, the tab keeps a plain text view and still runs commands.
  `Ctrl+Shift+T` opens a separate terminal window in the folder instead.
- **Remembers your place.** The tabs and the view you had open come back after
  a shell restart. The session is
  `~/.local/share/vantageexplorer/session.json`.
- **The active theme.** Every colour comes from the shell's theme tokens, so a
  theme switch retints the panel.

## Screenshots

Columns view, with the children of the selected folder and a preview column:

![Columns view with a preview column](docs/screenshots/columns.png)

Grid view with folder tiles and a selected tile:

![Grid view](docs/screenshots/grid.png)

Quick Look on `Space` over a text file:

![Quick Look over README.md](docs/screenshots/quicklook.png)

The terminal tab running nvim inside the panel:

![The terminal tab running nvim inside the panel](docs/screenshots/terminal.png)

## Install

```bash
omarchy plugin add https://github.com/wbrisenold/VantageExplorer.git --enable --yes
```

Put the folder icon on the bar once:

```bash
omarchy bar put wbrisenold.vantageexplorer --after omarchy.agents
```

`omarchy bar move wbrisenold.vantageexplorer` moves it to another section or
position. `omarchy plugin remove wbrisenold.vantageexplorer` removes it again.

The plugin folder needs `KwiTerminal.qml` next to `Explorer.qml`. That file is
the real terminal. Keep the two files together when you copy the plugin by
hand. The folder holds:

```
Explorer.qml      KwiTerminal.qml     manifest.json
BarWidget.qml     Browse.js           model/
```

The real terminal needs the KDE Kwi QML module. On Arch, build `kwi-git` from
the AUR; it also needs `kirigami-app-components`. Without that module the
plugin still loads, and the terminal tab shows the plain text view instead.

## How to use it

**Open it.** Click the folder icon on the bar. Or call it from a key of your
own; add one line to your bindings and pick a key that is free:

```conf
bind = SUPER, E, exec, omarchy-shell shell toggle wbrisenold.vantageexplorer '{}'
```

The plugin never edits your bindings. To start in a folder, pass a path:

```bash
omarchy-shell shell toggle wbrisenold.vantageexplorer '{"path":"/home/you/Downloads"}'
```

To open straight in a terminal tab:

```bash
omarchy-shell shell toggle wbrisenold.vantageexplorer '{"path":"/home/you/Downloads","mode":"terminal"}'
```

**It opens where you left it.** The tabs and view from your last close come
back, even after a shell restart. A folder that was deleted in the meantime
falls back to your home folder, and a path you pass on the command line still
wins.

**Move around.** Click the panel once so it takes the keyboard. `j`/`k` or the
arrow keys move, `h` goes up, `l` or `Enter` opens a folder or a file, and
`Backspace` goes up a level. Click a row to select it, double-click to open it.
`Tab` moves between the rail and the listing (or between the panes in dual
view). Click a breadcrumb to jump to that folder.

**See it large.** `Space` opens Quick Look on the selected file; `Space` or
`Esc` closes it.

**Tag and find.** Press `T` then `1` to `7` to give the selection a tag; the
same chord again removes it. `/` filters the listing by name, `tag:red` shows
one tag, `f` searches names under the folder and ranks them, and `Ctrl+G`
searches the content with `rg`.

**Work in a folder.** `Ctrl+Shift+N` makes a folder, `r` or `F2` renames,
`y` `x` `p` (or the Ctrl keys) copy, cut and paste, `dd` or `Delete` moves to
the trash, and `z` or `Ctrl+Z` undoes. `m` or a right click opens the menu.
Choose **Pin to rail** to keep a folder or file in the rail, or **Send with
LocalSend…** to send files to a device on your network.

**Take the folder with you.** `Ctrl+T`, or the terminal icon in the path bar,
adds a terminal tab in the folder on screen. `Ctrl+Alt+T` closes it and returns
to the folder tabs; `Ctrl+Q` closes the panel. Both keys work while the shell
has the keys, so `Esc` and `Ctrl+C` still reach the program.

## Keys

| Key | Action |
| --- | --- |
| `j` `k`, arrows | Move the cursor |
| `h` / `l` | Go to the parent / open the folder or file |
| `Enter` | Open the folder, or the file with the system handler |
| `Backspace` | Go to the parent folder |
| `Space` | Quick Look on the selection |
| `v` / `Shift+↑` `Shift+↓` | Pick a row / extend the picked range |
| `y` `x` `p` | Copy, cut, paste |
| `r` or `F2` | Rename |
| `dd` or `Delete` | Move to the trash |
| `z` or `Ctrl+Z` | Undo the last trash, move, rename or paste |
| `T`, then `1` to `7` | Set or clear a tag on the selection |
| `Ctrl+Shift+N` | New folder |
| `f` or `Ctrl+F` | Search names under this folder, ranked |
| `Ctrl+G` | Search inside the files with `rg` |
| `/` | Filter the listing by name, or `tag:red` |
| `:` or `Ctrl+L` | Type a path |
| `Alt+Left` / `Alt+Right` | Back / forward through visited folders |
| `Ctrl+1` `Ctrl+2` `Ctrl+3` `Ctrl+4` | List, columns, grid, dual pane |
| `t` / `w` / `1` to `9` / `Ctrl+Tab` | New tab / close tab / switch tab / next tab |
| `Ctrl+T` / `Ctrl+Shift+T` | Terminal tab here / terminal window here |
| `Ctrl+Alt+T` / `Ctrl+Q` | Close the terminal tab / close the panel from the terminal |
| `m` or right click | Context menu (row, rail item or empty space) |
| `Ctrl+B` | Show or hide the rail |
| `Ctrl+Shift+C` | Copy the path of the selection |
| `.` | Show hidden files |
| `s` | Cycle the sort: name, size, time |
| `?` | Show the key sheet |
| `q` or `Esc` | Close the panel |

The mouse gives the same actions and no more.

## What it does not do

- No SMB, SFTP, FTPS, WebDAV or NFS shares, no phones or cameras, no cloud
  drives, and no archive browsing. LocalSend is the send tool.
- LocalSend sends files only. It needs `localsend-cli` on `PATH`. It does not
  receive files. No Taildrop, AirDrop or Dropbox.
- No unmount or format; the Devices list shows mounted drives only.
- No replacement for the default file manager or the desktop file dialogs.
- One panel window on the focused screen.
- No drag out of the panel into another app: Wayland does not let a
  layer-shell surface hand a file to another application.
- No separate shelf in the bar; pins stay in the panel's rail. No plugins and
  no built-in editor.

`Delete` uses `gio trash`; a filesystem with no trash support (for example
`/tmp`) reports the failure in the status line.

## Check it locally

```bash
omarchy plugin validate .
./bin/tpl check
```

To try a working copy without a clone, place this folder at
`~/.config/omarchy/plugins/wbrisenold.vantageexplorer`, run
`omarchy-shell shell rescanPlugins`, then toggle it. A shell restart picks up a
changed entry point; saving a file reloads the rest.

## Working on this repo

The plugin is `manifest.json`, `Explorer.qml`, `BarWidget.qml`,
`KwiTerminal.qml`, `model/Browse.js` and `model/trash.py`. Everything else is
the engineering layer: agent instructions in [AGENTS.md](AGENTS.md), the
quality gate above, and the [Pilot](docs/agents/pilot.md) that owns setup,
spec, tickets, implementation and review.

Large tool output goes through Context Mode, one command, documented in
[docs/agents/context-mode.md](docs/agents/context-mode.md) and run as
`./bin/tpl context`.

## Credits and support

The panel's design and key map follow [Flea](https://github.com/thisisgm/flea)
by thisisgm (MIT). No Flea code is vendored: the plugin is QML written for
`omarchy-shell`.

This repository adapts engineering ideas from
[Freebuff](https://github.com/CodebuffAI/freebuff), including its agents,
docs, evals, runtime and tmux helpers. The Codebuff SDK informed the extra
adapter contract. Freebuff and the SDK are Apache-2.0, Copyright CodebuffAI.
The 26 Matt Pocock skills are MIT, Ponytail is MIT and Caveman is Apache-2.0.
The four essential skill hooks adapt the MIT
[claude-code-infrastructure-showcase](https://github.com/diet103/claude-code-infrastructure-showcase).
The optional agency-agents adapter is MIT, Copyright (c) 2025 AgentLand
Contributors.
No upstream Freebuff files are vendored; the tmux helper adapts the
bracketed-paste sequence. Context Mode is Elastic-2.0 and is installed by the
user, never vendored. The full credit and licence
record is in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Freebuff is free and ad-funded. On 2026-12-10 it had no official donation page.
Official support paths are the [optional paid plans](https://freebuff.com/plans),
[advertising that funds free access](https://freebuff.com/advertisers), and
the [Discord community](https://discord.gg/yXG3w7wxfs). Do not use an
unofficial donation link.
