# Vantage Explorer

A floating file explorer panel for the Omarchy desktop. It browses folders and
removable drives, previews files, moves them with the pointer, keeps your
working folders one click away, and follows the active Omarchy theme.

![The Vantage Explorer panel open on a home folder](docs/screenshots/explorer.png)

It is a shell plugin of kind `panel`, with a `bar-widget` entry for its bar
icon: QML inside `omarchy-shell`, no daemon, no second binary, no package of
its own. The panel is a layer-shell surface, so it floats over tiled windows
and reserves no space: opening it never moves or resizes them.

- **Repository:** <https://github.com/wbrisenold/VantageExplorer>
- **Licence:** MIT. The engineering layer this repo carries is documented in
  [AGENTS.md](AGENTS.md).

## Features

- **A panel, not an overlay.** A 560 by 560 box in the top right corner, on
  top of your tiled windows. It reserves no space, so nothing behind it moves,
  and it takes the keyboard only after you click it.
- **One icon on the bar.** A folder icon toggles the panel. Place it with one
  command, move it like any other bar widget.
- **Browse real folders and drives.** Home, Downloads, Pictures, Documents and
  Projects, plus every drive mounted under `/run/media`.
- **Preview in place.** Images, video posters through `ffmpegthumbnailer`,
  text with a head read, and the MIME type for anything else.
- **Type a path, walk back.** `Ctrl+L` turns the folder path in the footer into
  an input: type an absolute path, `~/…`, or a name inside this folder, and
  Return goes there. A typo leaves you where you were and says why.
  `Alt+Left` and `Alt+Right` step back and forward through the folders you
  visited; each tab keeps its own trail.
- **Undo the last file action.** `Ctrl+Z` puts back a file you trashed, moved,
  renamed or pasted. The panel keeps the last 20 actions in memory while it is
  loaded, and the status line says what will come back: `Moved done · ^z undo
  move a.txt`. An undo never overwrites: if the old name is taken again it
  stops and says so.
- **Pick several rows.** `Space` picks the row under the cursor and `Shift+↑`
  or `Shift+↓` widens the range. The header shows how many are picked, and
  copy, cut, trash and drag then act on all of them. `Esc` clears the picks.
- **Drag to move.** Drag a row onto a folder row, a place, or a tab, and the
  file moves there. An existing name stops the move; nothing is overwritten.
- **Pins.** Keep files and folders at the top of the Places column. They
  survive a shell restart and a plugin update.
- **Recent view.** Everything opened in any app, plus what changed under your
  home folder in the last week, newest first.
- **Tabs.** Several folders open at once, each with its own cursor, and a
  `Terminal` tab beside them. Every tab carries a `×`, or `Ctrl+W` closes the
  one on screen; closing the last folder tab takes it back to home instead of
  refusing. `+` opens the folder on screen in a new tab. Tabs shrink as they fill the strip and then scroll sideways;
  the active tab scrolls into view, and the terminal and `+` buttons stay
  pinned at the right edge.
- **Remembers your place.** The folder and the tabs you had open come back
  after you close the panel and after a shell restart. The session is
  `~/.local/share/vantageexplorer/session.json`.
- **Find.** Filter the folder by name, or search its content with `rg`. A
  folder with thousands of entries shows the first 2000 and says so in the
  footer; type more to narrow it.
- **File actions.** New folder, rename, copy, cut, paste, trash, and open with
  a chosen app.
- **Agent here.** `Ctrl+Alt+A` starts an agent CLI in the folder on screen, in
  a terminal window: `codex`, `freebuff`, `opencode`, `claude`, `aider` or
  `gemini`, whichever is installed. Type another name in the prompt to start
  that one instead. An agent also runs inside the terminal tab, because that
  tab is a real terminal: type `codex` or `claude` there and it starts in the
  panel. `Ctrl+Alt+A` works from the terminal tab too, and it opens the agent
  in a separate window.
- **Terminal here, copy path.** One key each, and the terminal has an icon in
  the header.
- **A terminal tab per folder.** Opening the terminal adds a tab with its own
  shell in the folder on screen; opening it again in that folder selects the
  tab that is already there. The tab strip then reads `Work`, `Work`, `Pictures`
  and so on, each with its own history.
- **A terminal tab.** The `Terminal` tab in the strip turns the whole body
  below it into a real shell in the open folder: a pty, a full screen and
  colour, so `vim`, `htop` and an agent CLI run inside the panel. `TERM` and
  `COLORTERM` are set, so colour and cursor keys work. Each terminal tab keeps
  its own shell while the plugin is loaded. `Ctrl+Alt+T` leaves the terminal
  tab and `Ctrl+Q` closes the panel, even while the shell has the keys. If the
  Kwi module is missing, the tab keeps a plain text view and still runs
  commands.
- **Free space in the footer.** The room left on the folder's drive, refreshed
  with every listing.
- **Deep name search.** `Ctrl+Shift+F` finds a name up to four folders down and
  lists each hit with its path.
- **The active theme.** Every colour comes from the shell's theme tokens, so a
  theme switch retints the panel.

## Screenshots

The folder view, with Places on the left, the listing in the middle and the
preview on the right:

![Folder view](docs/screenshots/explorer.png)

The Recent view, with the paths relative to your home folder:

![Recent view](docs/screenshots/recent.png)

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

To open straight on Recent:

```bash
omarchy-shell shell toggle wbrisenold.vantageexplorer '{"mode":"recent"}'
```

**It opens where you left it.** The folder and tabs from your last close come
back, even after a shell restart. A folder that was deleted in the meantime
falls back to your home folder, and a path you pass on the command line still
wins.

**Move around.** Click the panel once so it takes the keyboard. Use `j`/`k` or
the arrow keys, `Enter` to open a folder or a file, and `Backspace` to go up a
level. Click a row to select it, double-click to open it. `Tab` moves between
Places and the list.

**Move a file with the pointer.** Press a row, drag it onto a folder row or
onto a place, and release. The file moves there. The name chip follows the
pointer and the folder under it highlights. An existing name is never
overwritten: the move stops and the status line says so. A folder cannot be
dropped into its own subfolder.

**Keep a working folder.** Select a file or folder and press `Ctrl+P`, or
press `Ctrl+Shift+P` to pin the folder you are inside. The pin leads the Places
column with a star. Press the same key again to unpin.

**See what changed recently.** Click `Recent`, the first row of Places. It
lists files and folders opened in any app, plus what changed under your home
folder in the last week, newest first. Click a folder to walk into it, or a
file to open it.

**Work in a folder.** `Ctrl+Shift+N` makes a folder, `F2` renames, `Ctrl+C`,
`Ctrl+X` and `Ctrl+V` copy, cut and paste, `Delete` moves to the trash, and
`Ctrl+O` opens with an app of your choice. Copy first, remove after: a failed
move leaves the source in place.

**Take the folder with you.** Click the `Terminal` tab, or press `Ctrl+Alt+T`:
the whole body below the strip becomes a real shell in the folder on screen,
and the keys go to it. `vim`, `htop` and an agent CLI run there, with colour
and a full screen. `Ctrl+Alt+T` leaves the terminal tab and returns to the
folder tab; `Ctrl+Q` closes the panel. Both keys work while the shell has the
keys, so `Esc` and `Ctrl+C` still reach the program. `Ctrl+Shift+T` opens a
separate terminal window in the folder instead; `Ctrl+Shift+C` copies the full
path of the selection. The terminal icon in the header opens the terminal tab;
the copy icon copies a path.

The footer also shows how much room is left on the drive, for example
`42G free`, so a copy from a card can be sized before it starts.

**Keep a note to hand.** The note button in the header, or `Ctrl+Alt+N`, opens
a scratchpad over the panel. Type or paste text you want to keep, select part
of it with the mouse, and `Ctrl+Enter` or `copy all` copies the whole note. The
text saves as you type to `~/.local/share/vantageexplorer/notes.txt`, so it is
there after a restart. `Esc` closes it.

**Find something.** `/` filters the folder by name as you type. `Ctrl+F`
searches the content with ripgrep and shows the matches with their paths.
`Ctrl+Shift+F` searches names in the folder and up to four folders below it,
and each row shows the path from where you are.
`s` cycles the sort between name, size and time, `.` shows hidden files, and
`p` hides the preview column to give the list more room.

## Keys

| Key | Action |
| --- | --- |
| `j` / `k`, arrows | Move the cursor |
| `Enter` | Open the folder, or the file with the system handler |
| `Backspace` | Go to the parent folder |
| `Tab` | Move between Places and the listing |
| `/` | Filter the folder by name |
| `Ctrl+F` | Search the folder content with `rg` |
| `Ctrl+Shift+F` | Search names in this folder and four levels below |
| `Ctrl+T` / `Ctrl+W` / `Ctrl+Tab` | Open a tab / close it / next tab |
| `Ctrl+C` / `Ctrl+X` / `Ctrl+V` | Copy, cut, paste |
| `Delete` | Move to the trash |
| `Ctrl+Shift+N` | New folder |
| `F2` | Rename |
| `Ctrl+O` | Open with a chosen app |
| `Ctrl+P` / `Ctrl+Shift+P` | Pin the selection / pin the open folder |
| `Ctrl+Shift+T` / `Ctrl+Shift+C` | Terminal here / copy path |
| `Ctrl+Alt+T` | Open the terminal tab; close it while the terminal has the keys |
| `Ctrl+Q` | Close the panel from the terminal tab |
| `Ctrl+Alt+A` | Start an agent in this folder in a terminal window |
| `Space` / `Shift+↑` `Shift+↓` | Pick a row / extend the picked range |
| `Ctrl+L` / `Alt+Left` `Alt+Right` | Type a path / back and forward |
| `Ctrl+Alt+N` | Open or close the notes area |
| `Ctrl+Enter` | In notes: copy all of the text |
| `Ctrl+Z` | Undo the last trash, move, rename or paste |
| Drag a row | Move the file into the folder or place under the pointer |
| `.` | Show hidden files |
| `s` | Cycle the sort: name, size, time |
| `p` | Toggle the preview column |
| `q` / `Esc` | Close the panel |

The mouse gives the same actions and no more.

## What it does not do

- No SFTP, SMB, cloud drives or archive browsing.
- No unmount or format; the Places list shows mounted drives only.
- No replacement for the default file manager or the desktop file dialogs.
- One panel window on the focused screen.
- No drag out of the panel into another app: Wayland does not let a
  layer-shell surface hand a file to another application.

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
`model/Browse.js` and `model/recent.py`. Everything else is the engineering
layer: agent instructions in [AGENTS.md](AGENTS.md), the quality gate above,
and the [Pilot](docs/agents/pilot.md) that owns setup, spec, tickets,
implementation and review.

Large tool output goes through Context Mode, one command, documented in
[docs/agents/context-mode.md](docs/agents/context-mode.md) and run as
`./bin/tpl context`.

## Credits and support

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
